/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Concrete repositories (driven port implementations).
module uim.platform.customer_identity.persistence.repositories.repositories;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// class <Name>Repository : DocumentRepository!(Entity, Id), I<Name>Repository
private string repositoryClass(string name, string entity, string id, string collection) {
  return "class " ~ name ~ "Repository : DocumentRepository!(" ~ entity ~ ", " ~ id ~ "), I" ~ name ~ "Repository {"
    ~ " this(IDocumentStore store) { super(store, Collections." ~ collection ~ "); } }";
}

mixin(repositoryClass("SocialIdentity", "SocialIdentity", "SocialIdentityId", "identities"));
mixin(repositoryClass("ConsentStatement", "ConsentStatement", "ConsentStatementId", "statements"));
mixin(repositoryClass("ConsentRecord", "ConsentRecord", "ConsentRecordId", "consents"));
mixin(repositoryClass("IdentityProvider", "IdentityProvider", "IdentityProviderId", "providers"));
mixin(repositoryClass("ScreenSet", "ScreenSet", "ScreenSetId", "screenSets"));
mixin(repositoryClass("SitePolicy", "SitePolicy", "SitePolicyId", "policies"));
mixin(repositoryClass("ServiceAccount", "ServiceAccount", "ServiceAccountId", "accounts"));
mixin(repositoryClass("Role", "Role", "RoleId", "roles"));
mixin(repositoryClass("UserAccount", "UserAccount", "UserAccountId", "users"));

class CustomerRepository : DocumentRepository!(Customer, CustomerId), ICustomerRepository {
  this(IDocumentStore store) {
    super(store, Collections.customers);
  }

  Customer findByEmail(TenantId t, string email) {
    auto docs = matching(t, "email", email.toLower);
    return docs.length ? recordToEntity!(Customer, CustomerId)(docs[0]) : Customer.init;
  }

  size_t countSince(TenantId t, long since) {
    size_t n;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since)
        n++;
    return n;
  }
}

class CustomerSessionRepository : DocumentRepository!(CustomerSession, CustomerSessionId), ICustomerSessionRepository {
  this(IDocumentStore store) {
    super(store, Collections.sessions);
  }

  CustomerSession findByTokenHash(TenantId t, string tokenHash) {
    if (tokenHash.length == 0)
      return CustomerSession.init;
    auto docs = matching(t, "tokenHash", tokenHash);
    return docs.length ? recordToEntity!(CustomerSession, CustomerSessionId)(docs[0]) : CustomerSession.init;
  }
}

class CustomerEventRepository : DocumentRepository!(CustomerEvent, CustomerEventId), ICustomerEventRepository {
  this(IDocumentStore store) {
    super(store, Collections.events);
  }

  CustomerEvent[] findSince(TenantId t, long since) {
    Json[] docs;
    foreach (doc; store.all(collection, t.value))
      if (longField(doc, "createdAt") >= since)
        docs ~= doc;
    auto events = mapped(docs);
    events.reverse();
    return events;
  }

  size_t removeBefore(TenantId t, long cutoff) {
    return DocumentRepository!(CustomerEvent, CustomerEventId).removeBefore(t, "createdAt", cutoff);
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

/// All repositories over one document store.
CidRepositories createRepositories(IDocumentStore store) {
  CidRepositories r;
  r.customers = new CustomerRepository(store);
  r.sessions = new CustomerSessionRepository(store);
  r.identities = new SocialIdentityRepository(store);
  r.statements = new ConsentStatementRepository(store);
  r.consents = new ConsentRecordRepository(store);
  r.events = new CustomerEventRepository(store);
  r.providers = new IdentityProviderRepository(store);
  r.screenSets = new ScreenSetRepository(store);
  r.policies = new SitePolicyRepository(store);
  r.accounts = new ServiceAccountRepository(store);
  r.tenants = new TenantEntryRepository(store);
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
  Customer c;
  c.id = CustomerId("ada");
  c.tenantId = t;
  c.email = "ada@example.com";
  c.segments = ["vip", "newsletter"];
  c.createdAt = 50L.toSysTime;
  repos.customers.save(c);
  assert(repos.customers.findByEmail(t, "ADA@example.com").id == c.id && repos.customers.findByEmail(t, "x@y.z").id.isNull);
  assert(repos.customers.countSince(t, 40) == 1 && repos.customers.countSince(t, 60) == 0);
  assert(repos.customers.findById(t, c.id).segments == ["vip", "newsletter"]);
  CustomerSession s;
  s.id = CustomerSessionId("s1");
  s.tenantId = t;
  s.customerId = c.id;
  s.tokenHash = "abc";
  repos.sessions.save(s);
  assert(repos.sessions.findByTokenHash(t, "abc").id == s.id && repos.sessions.findByTokenHash(t, "").id.isNull);
  assert(repos.sessions.findByReference(t, "customerId", "ada").length == 1);
  foreach (i, at; [10L, 70L]) {
    CustomerEvent e;
    e.id = CustomerEventId("ev" ~ i.to!string);
    e.tenantId = t;
    e.customerId = c.id;
    e.createdAt = at.toSysTime;
    repos.events.save(e);
  }
  assert(repos.events.findSince(t, 0).map!(e => e.id.value).array == ["ev1", "ev0"] && repos.events.removeBefore(t, 20) == 1);
  assert(repos.tenants.purgeTenant(t) == 4 && repos.customers.countAll(t) == 0 && repos.logs.countAll(t) == 0);
}
