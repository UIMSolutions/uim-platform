/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.situation_automation.persistence.repositories.repositories;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("SituationTemplate", "SituationTemplate", "SituationTemplateId", "templates"));
mixin(repositoryClass("SituationAction", "SituationAction", "SituationActionId", "actions"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class SituationRepository : DocumentRepository!(Situation, SituationId), ISituationRepository {
  this(IDocumentStore store) {
    super(store, Collections.situations);
  }

  size_t countOpen(TenantId t, SituationTemplateId template_) {
    return matching(t, "situationTemplateId", template_.value).count!(doc =>
        !domainEnumOr!SituationStatus(textField(doc, "status"), SituationStatus.open).isClosed);
  }
}

class AutomationRuleRepository : DocumentRepository!(AutomationRule, AutomationRuleId), IAutomationRuleRepository {
  this(IDocumentStore store) {
    super(store, Collections.rules);
  }

  size_t countActive(TenantId t) {
    return store.all(collection, t.value).count!(doc => textField(doc, "status") != cast(string) RuleStatus.inactive);
  }
}

class TenantEntryRepository : DocumentRepository!(TenantEntry, TenantEntryId), ITenantEntryRepository {
  this(IDocumentStore store) {
    super(store, Collections.tenants);
  }

  size_t purgeTenant(TenantId t) {
    size_t n;
    foreach (c; allCollections)
      foreach (doc; store.all(c, t.value))
        if (store.remove(c, t.value, textField(doc, "id")))
          n++;
    return n;
  }
}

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

class StoredFileRepository : DocumentRepository!(StoredFile, StoredFileId), IStoredFileRepository {
  this(IDocumentStore store) {
    super(store, Collections.files);
  }

  long totalBytes(TenantId t) {
    long n;
    foreach (doc; store.all(collection, t.value))
      n += longField(doc, "size");
    return n;
  }
}

/// All repositories over one document store.
SituationAutomationRepositories createRepositories(IDocumentStore store) {
  SituationAutomationRepositories r;
  r.templates = new SituationTemplateRepository(store);
  r.situations = new SituationRepository(store);
  r.actions = new SituationActionRepository(store);
  r.rules = new AutomationRuleRepository(store);
  r.tenants = new TenantEntryRepository(store);
  r.roles = new RoleRepository(store);
  r.users = new UserAccountRepository(store);
  r.logs = new LogEntryRepository(store);
  r.files = new StoredFileRepository(store);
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
  SituationTemplate tpl;
  tpl.id = SituationTemplateId("late");
  tpl.tenantId = t;
  tpl.name = "Late delivery";
  tpl.labels = ["procurement"];
  repos.templates.save(tpl);
  AutomationRule r;
  r.id = AutomationRuleId("r1");
  r.tenantId = t;
  r.situationTemplateId = tpl.id;
  r.priority = 7;
  repos.rules.save(r);
  r.id = AutomationRuleId("r2");
  r.status = RuleStatus.inactive;
  repos.rules.save(r);
  Situation s;
  s.id = SituationId("s1");
  s.tenantId = t;
  s.situationTemplateId = tpl.id;
  repos.situations.save(s);
  s.id = SituationId("s2");
  s.status = SituationStatus.resolved;
  repos.situations.save(s);
  assert(repos.rules.findByReference(t, "situationTemplateId", "late").length == 2 && repos.rules.countActive(t) == 1);
  assert(repos.situations.countOpen(t, tpl.id) == 1);
  assert(repos.templates.findById(t, tpl.id).labels == ["procurement"] && repos.rules.findById(t, r.id).priority == 7);
  assert(repos.tenants.purgeTenant(t) == 6 && repos.templates.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
