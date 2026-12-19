/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A stored password (the Password Storage API of SAP BTP): a secret
/// under an alias, unique per account and application (case insensitive),
/// e.g. the password of a keystore or of a private key. The value is
/// stored sealed and write-only; applications read it with the Lookup
/// scope (every read is counted and audited).
module uim.platform.keystore.domain.entities.key_password;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// Longest stored password.
enum size_t maxPasswordValueLength = 4096;

struct KeyPassword {
  mixin TenantEntity!KeyPasswordId;

  string alias_; /// unique per account and application (case insensitive)
  string description;
  string accountId;
  string applicationId; /// "" = the account itself
  KeystoreId keystoreId; /// the keystore it opens (optional, informative)
  string value; /// sealed
  long reads; /// number of reads
  long lastReadAt; /// std time

  /// The owner of the alias: "acme" or "acme/shop".
  string owner() const {
    return applicationId.length ? accountId ~ "/" ~ applicationId : accountId;
  }

  void validate() const {
    requireId(id.value, "passwordId");
    requireAlias(alias_);
    requireMaxLength(description, 1000, "description");
    requireId(accountId, "accountId");
    requireOptionalId(applicationId, "applicationId");
    requireOptionalId(keystoreId.value, "keystoreId");
    requireText(value, "value");
  }
}

///
unittest {
  KeyPassword p;
  p.id = KeyPasswordId("p1");
  p.alias_ = "erp-client";
  p.accountId = "acme";
  assert(failsWith(KstErrorKind.invalid, () { p.validate(); }), "value required");
  p.value = "enc:v1:x";
  p.validate();
  assert(p.owner == "acme");
  p.applicationId = "shop";
  assert(p.owner == "acme/shop");
  p.applicationId = "a b";
  assert(failsWith(KstErrorKind.invalid, () { p.validate(); }));
}
