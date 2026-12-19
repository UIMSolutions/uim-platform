/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What consuming applications call (Lookup):
///
///   resolve        a keystore by name in the SAP lookup order (subscription
///                  → application → account, disabled ones skipped) with its
///                  file, password and entries opened, plus the trace
///   download       the same by id (a disabled keystore is refused)
///   readPassword   a stored password by alias, account and application
///
/// Every successful call is counted on the keystore or password (without
/// touching its change stamp) and audited; failed lookups are audited as
/// warnings.
module uim.platform.keystore.application.usecases.lookup;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

class LookupUseCase : KstInteractor, ILookupKeystores {
  protected ISecretCipher cipher;

  this(KstRepositories repos, IClock clock, IAuditTrail audit, IKstUnitOfWork unitOfWork, KstPolicy policy,
    ISecretCipher cipher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
  }

  LookupResult resolve(LookupRequest r) {
    r.caller.require(lookupScope);
    auto t = r.tenantId;
    auto name = r.name.strip;
    requireText(name, "name");
    auto account = accountOr(t, r.accountId);
    auto application = r.applicationId.strip;
    auto subscription = r.subscriptionId.strip;
    auto resolution = resolveKeystore(repos.keystores.findAll(t), name, account, application, subscription);
    if (!resolution.found) {
      emit("lookup.failed", t, r.caller.user, name, Json([
          "account": Json(account), "application": Json(application), "subscription": Json(subscription),
          "trace": Json(resolution.traceText)
        ]));
      throw KstException.notFound("keystore", name);
    }
    auto result = opened(t, resolution.keystore);
    result.steps = resolution.steps;
    count(t, resolution.keystore, r.caller.user, "lookup.done", Json([
        "name": Json(name), "level": Json(cast(string) resolution.keystore.level),
        "trace": Json(resolution.traceText)
      ]));
    return result;
  }

  LookupResult download(TenantId t, KeystoreId id, const Caller caller) {
    caller.require(lookupScope);
    auto k = required(repos.keystores.findById(t, id), "keystore", id.value);
    if (!k.isActive)
      throw KstException.ruleViolation("rule.keystoreDisabled", k.name);
    auto result = opened(t, k);
    count(t, k, caller.user, "download.done", Json(["name": Json(k.name)]));
    return result;
  }

  PasswordResult readPassword(PasswordRequest r) {
    r.caller.require(lookupScope);
    auto t = r.tenantId;
    auto alias_ = r.alias_.strip;
    requireText(alias_, "alias");
    auto account = accountOr(t, r.accountId);
    auto application = r.applicationId.strip;
    foreach (p; repos.passwords.findAll(t))
      if (p.accountId == account && p.applicationId == application && sameName(p.alias_, alias_))
        return reveal(t, p, r.caller.user);
    emit("passwordRead.failed", t, r.caller.user, alias_, Json([
        "account": Json(account), "application": Json(application)
      ]));
    throw KstException.notFound("keyPassword", application.length ? account ~ "/" ~ application ~ "/" ~ alias_
        : account ~ "/" ~ alias_);
  }

  PasswordResult readPasswordById(TenantId t, KeyPasswordId id, const Caller caller) {
    caller.require(lookupScope);
    return reveal(t, required(repos.passwords.findById(t, id), "keyPassword", id.value), caller.user);
  }

  protected PasswordResult reveal(TenantId t, KeyPassword p, UserId actor) {
    auto result = PasswordResult(p.id.value, p.alias_, p.accountId, p.applicationId, p.keystoreId.value,
      cipher.open(p.value));
    p.reads++;
    p.lastReadAt = now;
    repos.passwords.save(p);
    emit("passwordRead.done", t, actor, p.id.value, Json(["alias": Json(p.alias_), "owner": Json(p.owner)]));
    return result;
  }

  /// The keystore with its file, password and entries opened.
  protected LookupResult opened(TenantId t, const Keystore k) @trusted {
    LookupResult r;
    r.keystoreId = k.id.value;
    r.name = k.name;
    r.format = cast(string) k.format_;
    r.level = cast(string) k.level;
    r.owner = k.owner;
    r.content = cipher.open(k.content);
    r.password = cipher.open(k.password);
    r.fingerprint = k.fingerprint;
    r.sizeBytes = k.sizeBytes;
    auto entries = repos.entries.findByReference(t, "keystoreId", k.id.value);
    entries.sort!((a, b) => a.alias_ < b.alias_);
    foreach (e; entries)
      r.entries ~= LookupEntry(e.alias_, cast(string) e.entryType, cast(string) e.format_, e.keyAlgorithm, e.subject,
        e.issuer, e.serialNumber, e.fingerprint, e.validFrom, e.validTo, cipher.open(e.content));
    return r;
  }

  /// Count a lookup or download (the change stamp stays).
  protected void count(TenantId t, Keystore k, UserId actor, string event, Json data) {
    k.lookups++;
    k.lastLookupAt = now;
    repos.keystores.save(k);
    emit(event, t, actor, k.id.value, data);
  }
}
