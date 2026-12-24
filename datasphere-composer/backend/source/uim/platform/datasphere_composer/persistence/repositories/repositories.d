/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.datasphere_composer.persistence.repositories.repositories;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("DataProvider", "DataProvider", "DataProviderId", "providers"));
mixin(repositoryClass("DataProduct", "DataProduct", "DataProductId", "products"));
mixin(repositoryClass("UnificationRule", "UnificationRule", "UnificationRuleId", "rules"));
mixin(repositoryClass("DataSourceConfig", "DataSourceConfig", "DataSourceConfigId", "configs"));
mixin(repositoryClass("AttributeMapping", "AttributeMapping", "AttributeMappingId", "mappings"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class SourceRecordRepository : DocumentRepository!(SourceRecord, SourceRecordId), ISourceRecordRepository {
  this(IDocumentStore store) {
    super(store, Collections.records);
  }

  size_t[string] countsByProduct(TenantId t) {
    size_t[string] counts;
    foreach (doc; store.all(collection, t.value))
      counts[textField(doc, "dataProductId")]++;
    return counts;
  }

  long lastChange(TenantId t) {
    long last;
    foreach (doc; store.all(collection, t.value))
      last = max(last, longField(doc, "updatedAt"));
    return last;
  }
}

class CustomerProfileRepository : DocumentRepository!(CustomerProfile, CustomerProfileId), ICustomerProfileRepository {
  this(IDocumentStore store) {
    super(store, Collections.profiles);
  }

  size_t removeAll(TenantId t) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (store.remove(collection, t.value, textField(doc, "id")))
        n++;
    return n;
  }
}

class CompositionRunRepository : DocumentRepository!(CompositionRun, CompositionRunId), ICompositionRunRepository {
  this(IDocumentStore store) {
    super(store, Collections.runs);
  }

  size_t countSince(TenantId t, long since) {
    return store.all(collection, t.value).count!(doc => longField(doc, "startedAt") >= since);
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

  long[2] usage(TenantId t) {
    long[2] u;
    foreach (doc; store.all(collection, t.value)) {
      u[0]++;
      u[1] += longField(doc, "size");
    }
    return u;
  }
}

/// All repositories over one document store.
ComposerRepositories createRepositories(IDocumentStore store) {
  ComposerRepositories r;
  r.providers = new DataProviderRepository(store);
  r.products = new DataProductRepository(store);
  r.rules = new UnificationRuleRepository(store);
  r.configs = new DataSourceConfigRepository(store);
  r.mappings = new AttributeMappingRepository(store);
  r.records = new SourceRecordRepository(store);
  r.profiles = new CustomerProfileRepository(store);
  r.runs = new CompositionRunRepository(store);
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
  SourceRecord rec;
  rec.id = SourceRecordId("r1");
  rec.tenantId = t;
  rec.dataProductId = DataProductId("bp");
  rec.attributes = `{"Mail":"a@b.c"}`;
  rec.updatedAt = 77L.toSysTime;
  repos.records.save(rec);
  assert(repos.records.countsByProduct(t) == ["bp": size_t(1)] && repos.records.lastChange(t) == 77);
  CompositionRun run;
  run.id = CompositionRunId("run1");
  run.tenantId = t;
  run.startedAt = 100;
  run.findings = [Finding(FindingSeverity.warning, "emptyProduct", "product", "bp", ["BP"])];
  repos.runs.save(run);
  assert(repos.runs.countSince(t, 50) == 1 && repos.runs.findById(t, run.id).findings == run.findings);
  CustomerProfile prof;
  prof.id = CustomerProfileId("p1");
  prof.tenantId = t;
  prof.sourceRecordIds = ["r1"];
  repos.profiles.save(prof);
  assert(repos.profiles.findById(t, prof.id).sourceRecordIds == ["r1"]);
  assert(repos.tenants.purgeTenant(t) == 4 && repos.records.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
