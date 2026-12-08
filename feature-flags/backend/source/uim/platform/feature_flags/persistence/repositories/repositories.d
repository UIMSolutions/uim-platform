/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.feature_flags.persistence.repositories.repositories;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("Instance", "Instance", "InstanceId", "instances"));
mixin(repositoryClass("Rule", "Rule", "RuleId", "rules"));

class FlagRepository : DocumentRepository!(FeatureFlag, FlagId), IFlagRepository {
  this(IDocumentStore store) {
    super(store, Collections.flags);
  }

  /// Filters the records before mapping (every evaluation asks).
  FeatureFlag findByName(TenantId t, InstanceId instance, string name) {
    foreach (doc; store.all(collection, t.value))
      if (textField(doc, "instanceId") == instance.value && textField(doc, "name") == name)
        return recordToEntity!(FeatureFlag, FlagId)(doc);
    return FeatureFlag.init;
  }
}

mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class LogEntryRepository : DocumentRepository!(LogEntry, LogEntryId), ILogEntryRepository {
  this(IDocumentStore store) {
    super(store, Collections.logs);
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(LogEntry, LogEntryId).removeBefore(t, "createdAt", cutoff);
  }

  size_t countSince(TenantId t, long since, bool warningsOnly = false) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since && (!warningsOnly || textField(doc, "severity") != cast(string) LogSeverity.info))
        n++;
    return n;
  }

  LogEntry[] findSince(TenantId t, long since) {
    Json[] docs;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since)
        docs ~= doc;
    auto entries = mapped(docs);
    entries.reverse();
    return entries;
  }
}

/// All repositories over one document store.
FflRepositories createRepositories(IDocumentStore store) {
  FflRepositories r;
  r.instances = new InstanceRepository(store);
  r.flags = new FlagRepository(store);
  r.rules = new RuleRepository(store);
  r.roles = new RoleRepository(store);
  r.users = new UserAccountRepository(store);
  r.logs = new LogEntryRepository(store);
  return r;
}

///
unittest {
  auto repos = createRepositories(new MemoryDocumentStore);
  auto t = TenantId("t");
  foreach (i, at; [10L, 20L, 30L]) {
    LogEntry e;
    e.id = LogEntryId("e" ~ i.to!string);
    e.tenantId = t;
    e.createdAt = at.toSysTime;
    e.eventType = "x";
    e.severity = i == 2 ? LogSeverity.warning : LogSeverity.info;
    repos.logs.save(e);
  }
  assert(repos.logs.countSince(t, 20) == 2 && repos.logs.countSince(t, 0, true) == 1);
  assert(repos.logs.findSince(t, 20).map!(e => e.id.value).array == ["e2", "e1"], "newest first");
  assert(repos.logs.removeBefore(t, 25) == 2 && repos.logs.countAll(t) == 1);
  FeatureFlag f;
  f.id = FlagId("f");
  f.tenantId = t;
  f.instanceId = InstanceId("shop");
  f.name = "dark-mode";
  repos.flags.save(f);
  assert(repos.flags.findByName(t, InstanceId("shop"), "dark-mode").id == f.id);
  assert(repos.flags.findByName(t, InstanceId("app"), "dark-mode").isNull);
  Rule r;
  r.id = RuleId("r");
  r.tenantId = t;
  r.flagId = f.id;
  r.instanceId = f.instanceId;
  repos.rules.save(r);
  assert(repos.rules.findByReference(t, "flagId", "f").length == 1);
  assert(repos.rules.removeByReference(t, "instanceId", "shop") == 1 && repos.rules.countAll(t) == 0);
}
