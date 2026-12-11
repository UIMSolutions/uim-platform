/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Helpers shared by the interactors: the policy, auditing, references and
/// the generic resource interactor (create / PATCH / get / list / delete
/// with validation, immutable attributes, scope checks and audit entries).
module uim.platform.customer_identity.application.services.support;

import std.traits : FieldNameTuple;
import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Business limits and switches of the interactors (from the configuration).
struct CidPolicy {
  int maxFailedLogins = 5; /// failed logins of users before a temporary lock
  long lockSeconds = 900; /// duration of the temporary lock of users
  size_t minPasswordLength = 10; /// passwords of users (customers: the site policy)
  long logRetentionDays = 30; /// audit log entries are purged afterwards
  long sessionRetentionDays = 30; /// ended customer sessions are purged afterwards
  long accountExpiryWarningDays = 14; /// expiring applications are notified
  bool revealCodes; /// return verification and reset codes to the caller (development, tests)
  string providerTenant = "default"; /// the tenant that holds the tenant registry
}

/// API name of an input member ("version_" → "version": D keywords).
string apiName(string member) pure {
  return member.length > 1 && member[$ - 1] == '_' ? member[0 .. $ - 1] : member;
}

/// Actor of the worker and of the start-up.
enum string systemActor = "system";

/// Return the entity or throw notFound (term: catalog term key).
T required(T)(T entity, string term, lazy string id) {
  if (entity.isNull)
    throw CidException.notFound(term, id);
  return entity;
}

/// Initialise id, tenant and audit fields of a new entity.
void stampCreated(E, TId)(ref E entity, TenantId tenantId, UserId actor, string id, long now) {
  if (tenantId.isNull)
    throw CidException.invalid("error.required", "@field.tenant");
  entity.id = TId(id);
  entity.tenantId = tenantId;
  entity.createdAt = now.toSysTime;
  entity.updatedAt = entity.createdAt;
  entity.createdBy = actor;
  entity.updatedBy = actor;
}

/// Refresh the audit fields of a changed entity.
void stampUpdated(E)(ref E entity, UserId actor, long now) {
  entity.updatedAt = now.toSysTime;
  entity.updatedBy = actor;
}

/// Trimmed, de-duplicated, non-empty list entries (references, labels, roles).
string[] cleanList(const string[] values) {
  string[] result;
  foreach (v; values) {
    auto s = v.strip;
    if (s.length && !result.canFind(s))
      result ~= s;
  }
  return result;
}

/// Base class of all interactors: repositories, clock, audit trail, unit of work and policy.
abstract class CidInteractor {
  protected CidRepositories repos;
  protected IClock clock;
  protected IAuditTrail audit;
  protected ICidUnitOfWork unitOfWork;
  protected CidPolicy policy;
  private long lastTime; /// strictly increasing creation times keep lists in order

  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.audit = audit !is null ? audit : new NullAuditTrail;
    this.unitOfWork = unitOfWork !is null ? unitOfWork : new ImmediateCidUnitOfWork;
    this.policy = policy;
  }

  protected long now() {
    return clock.now();
  }

  /// A creation time after the previous one of this interactor (stable order).
  protected long nextTime() {
    auto at = now;
    if (at <= lastTime)
      at = lastTime + 1;
    lastTime = at;
    return at;
  }

  protected void emit(string type, TenantId t, UserId actor, string subject, Json data = Json.emptyObject) {
    audit.record(type, t, actor, subject, data);
  }

  protected void batch(scope void delegate() @safe work) {
    unitOfWork.batch(work);
  }

  // ── references ─────────────────────────────────────────────────────────

  protected Customer customerOf(TenantId t, string id) {
    return required(repos.customers.findById(t, CustomerId(id.strip)), "customer", id.strip);
  }

  protected ConsentStatement statementOf(TenantId t, string id) {
    return required(repos.statements.findById(t, ConsentStatementId(id.strip)), "statement", id.strip);
  }

  protected IdentityProvider providerOf(TenantId t, string id) {
    return required(repos.providers.findById(t, IdentityProviderId(id.strip)), "provider", id.strip);
  }

  /// The active site policy of the tenant (the built-in default if none).
  protected SitePolicy activePolicyOf(TenantId t) {
    foreach (p; repos.policies.findAll(t))
      if (p.active)
        return p;
    return defaultSitePolicy();
  }

  // ── customer activity ──────────────────────────────────────────────────

  /// Record an entry of the customer's activity.
  protected void recordEvent(TenantId t, CustomerId customer, CustomerAction action, UserId actor, ClientInfo client,
    string details = "", bool success = true) {
    CustomerEvent e;
    stampCreated!(CustomerEvent, CustomerEventId)(e, t, actor, newResourceId(), nextTime);
    e.customerId = customer;
    e.action = action;
    e.success = success;
    e.ipAddress = client.ipAddress.length > 64 ? client.ipAddress[0 .. 64] : client.ipAddress;
    e.userAgent = client.userAgent.length > 512 ? client.userAgent[0 .. 512] : client.userAgent;
    e.details = details.length > 2000 ? details[0 .. 2000] : details;
    repos.events.save(e);
  }

  /// End the active sessions of a customer; returns the count.
  protected size_t endSessions(TenantId t, CustomerId customer, SessionStatus how, string reason) {
    size_t n;
    auto at = now;
    foreach (s; repos.sessions.findByReference(t, "customerId", customer.value))
      if (s.end(how, at, reason)) {
        repos.sessions.save(s);
        n++;
      }
    return n;
  }

  // ── multi tenancy ──────────────────────────────────────────────────────

  /// The registry entry of a tenant (TenantEntry.init if not registered).
  protected TenantEntry tenantEntryOf(TenantId t) {
    if (t.value == policy.providerTenant)
      return TenantEntry.init;
    return repos.tenants.findById(TenantId(policy.providerTenant), TenantEntryId(t.value));
  }

  /// The quotas of a tenant (unregistered tenants are unlimited).
  protected TenantQuota tenantQuotaOf(TenantId t) {
    auto e = tenantEntryOf(t);
    return e.isNull ? TenantQuota.init : e.quota;
  }
}

/// SHA-256 (hex) of a session token or one-time code: only the digest is stored.
string tokenDigest(string token) @trusted {
  import std.digest.sha : sha256Of;
  import std.digest : toHexString, LetterCase;

  return toHexString!(LetterCase.lower)(sha256Of(token)).idup;
}

/// Constant time comparison of two digests.
bool digestEquals(string a, string b) pure {
  if (a.length != b.length || a.length == 0)
    return false;
  ubyte diff;
  foreach (i; 0 .. a.length)
    diff |= a[i] ^ b[i];
  return diff == 0;
}

/// ISO date or timestamp → std time; a date as end of validity means the
/// end of that day ("2026-12-31" → 2026-12-31T23:59:59.9999999Z).
long validityTime(string text, string field, bool end = false) {
  auto t = text.strip;
  auto value = parseIsoTime(t, field);
  if (end && t.length == 10 && value != 0)
    value = plusDays(value, 1) - 1;
  return value;
}

/// std time → ISO date (whole days) or timestamp (for the API).
string validityText(long stdTime, bool end = false) {
  if (stdTime <= 0)
    return "";
  auto probe = end ? stdTime + 1 : stdTime;
  if (probe % hnsecsPerDayL == 0)
    return isoDateText(stdTime);
  return isoTimeText(stdTime);
}

/// Generic interactor of a maintained resource. Subclasses map the input
/// onto the entity (fromInput/toInput), decide visibility and authorize
/// writes by the data (owner, state).
abstract class ResourceInteractor(TEntity, TId, TInput) : CidInteractor, IManageResource!(TEntity, TId, TInput) {
  this(CidRepositories repos, IClock clock, IAuditTrail audit, ICidUnitOfWork unitOfWork, CidPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected abstract ICidRepository!(TEntity, TId) store();
  /// Catalog term of the resource ("customer", "provider", …; messages)
  protected abstract string term();
  /// "customer" (audit entries)
  protected abstract string eventPrefix();
  protected abstract TInput toInput(const TEntity e);
  /// Map (parse, check references); creating = false for updates.
  protected abstract void fromInput(TenantId t, ref TEntity e, TInput input, bool creating, const Caller caller);

  /// Input members that cannot change after creation.
  protected string[] immutableAttributes() {
    return null;
  }

  /// May the caller see the entity (default: yes)?
  protected bool visible(const TEntity e, const Caller caller) {
    return true;
  }

  /// The scope that creates, changes and deletes (Manage, Configure, Admin).
  protected abstract string writeScope();

  /// May the caller create, change or delete the entity? Throws forbidden /
  /// ruleViolation (default: the write scope).
  protected void authorizeWrite(TenantId t, const TEntity e, const Caller caller) {
    caller.require(writeScope);
  }

  /// Validation of the entity (default: e.validate()).
  protected void check(TenantId t, const TEntity e) {
    static if (__traits(compiles, e.validate()))
      e.validate();
  }

  /// Checks after mapping and validation, before saving (cross-entity rules).
  protected void beforeSave(TenantId t, ref TEntity e, bool creating, const string[] changed, const Caller caller) {
  }

  /// Follow-up writes of a new entity (inside the batch of the creation).
  protected void afterCreate(TenantId t, ref TEntity e, const Caller caller) {
  }

  /// Reference checks and cascades (inside the batch of the removal);
  /// returns the audit data of the removal (e.g. cascaded counts).
  protected Json beforeRemove(TenantId t, const TEntity e, const Caller caller) {
    return Json.emptyObject;
  }

  TEntity create(CreateCommand!TInput c) {
    auto id = idOrNew(c.id, "id");
    if (store.existsById(c.tenantId, TId(id)))
      throw CidException.exists(term, id);
    TInput input;
    c.input.applyTo(input);
    TEntity e;
    stampCreated!(TEntity, TId)(e, c.tenantId, c.caller.user, id, nextTime);
    fromInput(c.tenantId, e, input, true, c.caller);
    authorizeWrite(c.tenantId, e, c.caller);
    check(c.tenantId, e);
    beforeSave(c.tenantId, e, true, c.input.fields, c.caller);
    batch(() {
      store.save(e);
      afterCreate(c.tenantId, e, c.caller);
    });
    emit(eventPrefix ~ ".created", c.tenantId, c.caller.user, id);
    return e;
  }

  TEntity update(UpdateCommand!TInput c) @trusted {
    auto e = get(c.tenantId, TId(c.id), c.caller);
    authorizeWrite(c.tenantId, e, c.caller);
    auto before = toInput(e);
    auto after = before;
    c.changes.applyTo(after);
    auto fixed = immutableAttributes;
    string[] changed;
    static foreach (name; FieldNameTuple!TInput) {
      if (__traits(getMember, after, name) != __traits(getMember, before, name)) {
        if (fixed.canFind(name))
          throw CidException.invalid("error.immutable", apiName(name), c.id);
        changed ~= name;
      }
    }
    fromInput(c.tenantId, e, after, false, c.caller);
    authorizeWrite(c.tenantId, e, c.caller);
    check(c.tenantId, e);
    beforeSave(c.tenantId, e, false, changed, c.caller);
    stampUpdated(e, c.caller.user, now);
    store.save(e);
    emit(eventPrefix ~ ".updated", c.tenantId, c.caller.user, c.id, Json([
        "fields": Json(changed.map!apiName.join(","))
      ]));
    return e;
  }

  TEntity get(TenantId t, TId id, const Caller caller) {
    auto e = store.findById(t, id);
    if (e.isNull || !visible(e, caller))
      throw CidException.notFound(term, id.value);
    return e;
  }

  TEntity[] list(TenantId t, const Caller caller) {
    return store.findAll(t).filter!(e => visible(e, caller)).array;
  }

  void remove(TenantId t, TId id, const Caller caller) {
    auto e = get(t, id, caller);
    authorizeWrite(t, e, caller);
    Json data;
    batch(() {
      data = beforeRemove(t, e, caller);
      store.removeById(t, id);
    });
    emit(eventPrefix ~ ".deleted", t, caller.user, id.value, data);
  }
}

/// Unique names (case insensitive) of providers, screen sets, policies, ….
void requireUniqueName(E)(E[] others, const E e, string term) {
  import std.uni : icmp;

  foreach (o; others)
    if (o.id != e.id && icmp(o.name, e.name) == 0)
      throw CidException.conflict("rule.nameExists", "@term." ~ term, e.name);
}

///
unittest {
  assert(apiName("version_") == "version" && apiName("name") == "name");
  assert(cleanList([" a", "b ", "a", ""]) == ["a", "b"]);
  auto end = validityTime("2026-12-31", "date", true);
  assert(isoTimeText(end) == "2026-12-31T23:59:59Z" && validityText(end, true) == "2026-12-31");
  assert(validityText(validityTime("2026-01-01T08:30:00Z", "date")) == "2026-01-01T08:30:00Z");
  assert(validityTime("", "date") == 0);
  IdentityProvider x, y;
  x.id = IdentityProviderId("x");
  x.name = "Google";
  y.id = IdentityProviderId("y");
  y.name = "GOOGLE";
  assert(failsWith(CidErrorKind.conflict, () { requireUniqueName([x], y, "provider"); }));
  requireUniqueName([y], y, "provider");
  assert(tokenDigest("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
  assert(digestEquals("ab", "ab") && !digestEquals("ab", "ac") && !digestEquals("", ""));
}
