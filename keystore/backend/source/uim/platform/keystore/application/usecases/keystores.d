/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintenance of keystores, key entries and stored passwords (read: Read,
/// write: Manage):
///
///   keystores   unique names per level and owner; the file must match its
///               format (JKS / JCEKS magic number, PKCS#12 structure, PEM
///               blocks); file and password are sealed and write-only; the
///               blocks of an uploaded PEM keystore become its key entries;
///               deleting a keystore deletes its entries and unlinks the
///               stored passwords that referred to it
///   entries     unique aliases per keystore (case insensitive);
///               certificates are read (subject, issuer, validity,
///               fingerprint, chain), private keys detected (algorithm),
///               secret keys checked; the content is sealed
///   passwords   unique aliases per account and application; the value is
///               sealed and write-only
///
/// Quotas of the tenant's plan limit the number of each.
module uim.platform.keystore.application.usecases.keystores;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

class ManageKeystoresUseCase : ResourceInteractor!(Keystore, KeystoreId, KeystoreInput), IManageKeystores {
  protected ISecretCipher cipher;

  this(KstRepositories repos, IClock clock, IAuditTrail audit, IKstUnitOfWork unitOfWork, KstPolicy policy,
    ISecretCipher cipher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
  }

  protected override IKstRepository!(Keystore, KeystoreId) store() {
    return repos.keystores;
  }

  protected override string term() {
    return "keystore";
  }

  protected override string eventPrefix() {
    return "keystore";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// File and password are write-only: "" in the input keeps the stored value.
  protected override KeystoreInput toInput(const Keystore e) {
    return KeystoreInput(e.name, e.description, cast(string) e.format_, cast(string) e.level, e.accountId,
      e.applicationId, e.subscriptionId, "", "", cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref Keystore e, KeystoreInput i, bool creating, const Caller caller) {
    auto previousFormat = e.format_;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.format_ = parseDomainEnumOr!KeystoreFormat(i.format_, KeystoreFormat.p12, "format");
    e.level = parseDomainEnumOr!KeystoreLevel(i.level, KeystoreLevel.account, "level");
    e.accountId = accountOr(t, i.accountId);
    e.applicationId = i.applicationId.strip;
    e.subscriptionId = i.subscriptionId.strip;
    e.status = parseDomainEnumOr!KeystoreStatus(i.status, KeystoreStatus.active, "status");
    if (i.password.length) {
      requireMaxLength(i.password, maxPasswordValueLength, "password");
      e.password = cipher.seal(i.password);
    }
    string content;
    if (i.content.strip.length)
      content = i.content.strip;
    else if (e.content.length && (creating || e.format_ != previousFormat))
      content = cipher.open(e.content); // a changed format must still match the stored file
    if (content.length == 0)
      return; // validate() reports a missing file
    if (content.length > maxKeystoreBytes * 4 / 3 + 4)
      throw KstException.invalid("error.tooLarge", "@field.content", maxKeystoreBytes.to!string);
    auto info = readKeystoreFile(content, e.format_);
    if (info.sizeBytes > maxKeystoreBytes)
      throw KstException.invalid("error.tooLarge", "@field.content", maxKeystoreBytes.to!string);
    e.sizeBytes = info.sizeBytes;
    e.fingerprint = info.fingerprint;
    e.fileEntries = info.entries;
    if (i.content.strip.length)
      e.content = cipher.seal(content);
  }

  protected override void beforeSave(TenantId t, ref Keystore e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.keystores.findAll(t))
      if (o.id != e.id && o.level == e.level && o.owner == e.owner && sameName(o.name, e.name))
        throw KstException.conflict("rule.keystoreNameExists", e.name, "@level." ~ cast(string) e.level, e.owner);
    if (creating) {
      auto limit = tenantQuotaOf(t).keystores;
      if (TenantQuota.exceeded(limit, repos.keystores.countAll(t)))
        throw KstException.ruleViolation("rule.quotaKeystores", t.value, limit.to!string);
    }
  }

  /// The blocks of a PEM keystore become its entries (within the entry quota).
  protected override void afterCreate(TenantId t, ref Keystore e, const Caller caller) {
    if (e.format_ == KeystoreFormat.pem)
      importPemEntries(t, e, caller.user);
  }

  /// One entry per certificate and private key block of the PEM file.
  protected void importPemEntries(TenantId t, const Keystore k, UserId actor) @trusted {
    auto blocks = allPemBlocks(cipher.open(k.content));
    auto hasKey = blocks.any!(b => b.label.endsWith("PRIVATE KEY"));
    auto limit = tenantQuotaOf(t).entries;
    string[] aliases;
    size_t keys, certificates;
    foreach (b; blocks) {
      if (TenantQuota.exceeded(limit, repos.entries.countAll(t)))
        break;
      KeyEntry entry;
      if (b.label == "CERTIFICATE") {
        auto x = parseDer(b.der);
        entry.entryType = hasKey ? KeyEntryType.certificate : KeyEntryType.trustedCertificate;
        entry.subject = x.subject;
        entry.issuer = x.issuer;
        entry.serialNumber = x.serialNumber;
        entry.fingerprint = x.fingerprint;
        entry.validFrom = x.validFrom;
        entry.validTo = x.validTo;
        entry.keyAlgorithm = x.keyAlgorithm;
        entry.chainLength = 1;
        entry.alias_ = aliasOf(commonName(x.subject), "certificate-" ~ (++certificates).to!string, aliases);
      } else if (b.label.endsWith("PRIVATE KEY")) {
        auto details = readPrivateKey(b.text, EntryFormat.pem);
        entry.entryType = KeyEntryType.privateKey;
        entry.keyAlgorithm = details.algorithm;
        entry.fingerprint = details.fingerprint;
        entry.alias_ = aliasOf("", "private-key-" ~ (++keys).to!string, aliases);
      } else
        continue;
      aliases ~= entry.alias_;
      stampCreated!(KeyEntry, KeyEntryId)(entry, t, actor, newResourceId(), nextTime);
      entry.keystoreId = k.id;
      entry.format_ = EntryFormat.pem;
      entry.content = cipher.seal(b.text);
      entry.validate();
      repos.entries.save(entry);
      emit("entry.created", t, actor, entry.id.value, Json(["keystore": Json(k.name), "alias": Json(entry.alias_)]));
    }
  }

  /// Entries cascade; stored passwords lose their reference.
  protected override Json beforeRemove(TenantId t, const Keystore e, const Caller caller) @trusted {
    auto entries = repos.entries.findAll(t).filter!(x => x.keystoreId == e.id).array;
    foreach (x; entries)
      repos.entries.removeById(t, x.id);
    foreach (p; repos.passwords.findAll(t))
      if (p.keystoreId == e.id) {
        p.keystoreId = KeystoreId.init;
        repos.passwords.save(p);
      }
    return Json(["name": Json(e.name), "entries": Json(entries.length)]);
  }

  override Keystore get(TenantId t, KeystoreId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Keystore[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

/// The CN of a subject ("CN=shop-client, O=UIM" → "shop-client").
string commonName(string subject) {
  foreach (part; subject.split(","))
    if (part.strip.startsWith("CN="))
      return part.strip[3 .. $];
  return "";
}

/// A free alias from a preferred text (sanitized; "" or taken → the fallback, numbered if needed).
string aliasOf(string preferred, string fallback, const string[] taken) {
  string cleaned;
  foreach (c; preferred.toLower)
    cleaned ~= (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '.' || c == '-' || c == '_' ? c : '-';
  while (cleaned.length && !isValidAlias(cleaned))
    cleaned = cleaned[1 .. $];
  if (cleaned.length > maxAliasLength)
    cleaned = cleaned[0 .. maxAliasLength];
  auto candidate = cleaned.length ? cleaned : fallback;
  auto alias_ = candidate;
  for (size_t n = 2; taken.any!(a => sameName(a, alias_)); n++)
    alias_ = candidate ~ "-" ~ n.to!string;
  return alias_;
}

class ManageKeyEntriesUseCase : ResourceInteractor!(KeyEntry, KeyEntryId, KeyEntryInput), IManageKeyEntries {
  protected ISecretCipher cipher;

  this(KstRepositories repos, IClock clock, IAuditTrail audit, IKstUnitOfWork unitOfWork, KstPolicy policy,
    ISecretCipher cipher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
  }

  protected override IKstRepository!(KeyEntry, KeyEntryId) store() {
    return repos.entries;
  }

  protected override string term() {
    return "entry";
  }

  protected override string eventPrefix() {
    return "entry";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// An entry stays in its keystore.
  protected override string[] immutableAttributes() {
    return ["keystoreId"];
  }

  /// The content is write-only ("" keeps it).
  protected override KeyEntryInput toInput(const KeyEntry e) {
    return KeyEntryInput(e.keystoreId.value, e.alias_, e.description, cast(string) e.entryType, cast(string) e.format_,
      "", e.keyAlgorithm, validityText(e.validFrom), validityText(e.validTo, true));
  }

  protected override void fromInput(TenantId t, ref KeyEntry e, KeyEntryInput i, bool creating, const Caller caller) {
    if (creating)
      e.keystoreId = keystoreOf(t, i.keystoreId).id;
    e.alias_ = i.alias_.strip;
    e.description = i.description.strip;
    e.entryType = parseDomainEnumOr!KeyEntryType(i.entryType, KeyEntryType.trustedCertificate, "entryType");
    e.format_ = parseDomainEnumOr!EntryFormat(i.format_, EntryFormat.pem, "format");
    e.keyAlgorithm = i.keyAlgorithm.strip;
    e.validFrom = validityTime(i.validFrom, "validFrom");
    e.validTo = validityTime(i.validTo, "validTo", true);
    auto content = i.content.strip.length ? i.content.strip : (e.content.length ? cipher.open(e.content) : "");
    if (content.length == 0)
      return; // validate() reports the missing content
    if (content.length > maxEntryBytes)
      throw KstException.invalid("error.tooLarge", "@field.content", maxEntryBytes.to!string);
    if (isCertificate(e.entryType)) {
      // the certificate itself is the source of truth
      auto x = readCertificate(content, e.format_);
      e.subject = x.subject;
      e.issuer = x.issuer;
      e.serialNumber = x.serialNumber;
      e.fingerprint = x.fingerprint;
      e.validFrom = x.validFrom;
      e.validTo = x.validTo;
      e.keyAlgorithm = x.keyAlgorithm;
      e.chainLength = x.certificates;
    } else {
      auto k = e.entryType == KeyEntryType.privateKey ? readPrivateKey(content, e.format_) : readSecretKey(content);
      if (e.keyAlgorithm.length == 0 || (e.entryType == KeyEntryType.privateKey && k.algorithm != "encrypted"))
        e.keyAlgorithm = k.algorithm;
      e.fingerprint = k.fingerprint;
      e.subject = "";
      e.issuer = "";
      e.serialNumber = "";
      e.chainLength = 0;
    }
    if (i.content.strip.length)
      e.content = cipher.seal(content);
  }

  protected override void beforeSave(TenantId t, ref KeyEntry e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.entries.findByReference(t, "keystoreId", e.keystoreId.value))
      if (o.id != e.id && sameName(o.alias_, e.alias_))
        throw KstException.conflict("rule.aliasExists", keystoreName(t, e.keystoreId), e.alias_);
    if (creating) {
      auto limit = tenantQuotaOf(t).entries;
      if (TenantQuota.exceeded(limit, repos.entries.countAll(t)))
        throw KstException.ruleViolation("rule.quotaEntries", t.value, limit.to!string);
    }
  }

  protected override Json beforeRemove(TenantId t, const KeyEntry e, const Caller caller) {
    return Json(["alias": Json(e.alias_), "keystore": Json(keystoreName(t, e.keystoreId))]);
  }

  protected string keystoreName(TenantId t, KeystoreId id) {
    auto k = repos.keystores.findById(t, id);
    return k.isNull ? id.value : k.name;
  }

  override KeyEntry get(TenantId t, KeyEntryId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override KeyEntry[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageKeyPasswordsUseCase : ResourceInteractor!(KeyPassword, KeyPasswordId, KeyPasswordInput), IManageKeyPasswords {
  protected ISecretCipher cipher;

  this(KstRepositories repos, IClock clock, IAuditTrail audit, IKstUnitOfWork unitOfWork, KstPolicy policy,
    ISecretCipher cipher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
  }

  protected override IKstRepository!(KeyPassword, KeyPasswordId) store() {
    return repos.passwords;
  }

  protected override string term() {
    return "keyPassword";
  }

  protected override string eventPrefix() {
    return "keyPassword";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// The value is write-only ("" keeps it).
  protected override KeyPasswordInput toInput(const KeyPassword e) {
    return KeyPasswordInput(e.alias_, e.description, e.accountId, e.applicationId, e.keystoreId.value, "");
  }

  protected override void fromInput(TenantId t, ref KeyPassword e, KeyPasswordInput i, bool creating,
    const Caller caller) {
    e.alias_ = i.alias_.strip;
    e.description = i.description.strip;
    e.accountId = accountOr(t, i.accountId);
    e.applicationId = i.applicationId.strip;
    e.keystoreId = keystoreRef(t, i.keystoreId);
    if (i.value.length) {
      requireMaxLength(i.value, maxPasswordValueLength, "value");
      e.value = cipher.seal(i.value);
    }
  }

  protected override void beforeSave(TenantId t, ref KeyPassword e, bool creating, const string[] changed,
    const Caller caller) {
    foreach (o; repos.passwords.findAll(t))
      if (o.id != e.id && o.owner == e.owner && sameName(o.alias_, e.alias_))
        throw KstException.conflict("rule.passwordAliasExists", e.alias_, e.owner);
    if (creating) {
      auto limit = tenantQuotaOf(t).passwords;
      if (TenantQuota.exceeded(limit, repos.passwords.countAll(t)))
        throw KstException.ruleViolation("rule.quotaPasswords", t.value, limit.to!string);
    }
  }

  protected override Json beforeRemove(TenantId t, const KeyPassword e, const Caller caller) {
    return Json(["alias": Json(e.alias_), "owner": Json(e.owner)]);
  }

  override KeyPassword get(TenantId t, KeyPasswordId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override KeyPassword[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

///
unittest {
  assert(commonName("CN=shop-client, O=UIM Demo, C=DE") == "shop-client" && commonName("O=x") == "");
  assert(aliasOf("Shop Client", "certificate-1", []) == "shop-client");
  assert(aliasOf("shop-client", "x", ["Shop-Client"]) == "shop-client-2");
  assert(aliasOf("*.example.com", "x", []) == "example.com", "leading characters that cannot start an alias are dropped");
  assert(aliasOf("", "private-key-1", []) == "private-key-1");
}
