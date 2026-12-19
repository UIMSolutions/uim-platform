/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A keystore: a file of keys and certificates (JKS, JCEKS, PKCS#12, PEM)
/// on one of three levels, as in the SAP BTP Keystore Service:
///
///   account       accountId                                 shared by all applications
///   application   accountId, applicationId                  one application
///   subscription  accountId, applicationId, subscriptionId  one subscription of an application
///
/// Names are unique per level and owner; a lookup by name searches
/// subscription → application → account (domain.services.resolution).
/// Content and password are stored sealed by the secret cipher
/// ("enc:v1:…") and only leave the service through a lookup or a download
/// (Lookup scope).
module uim.platform.keystore.domain.entities.keystore;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// Largest keystore file (decoded bytes).
enum size_t maxKeystoreBytes = 512 * 1024;

struct Keystore {
  mixin TenantEntity!KeystoreId;

  string name; /// unique per level and owner (usually the file name, "erp-client.p12")
  string description;
  KeystoreFormat format_ = KeystoreFormat.p12;
  KeystoreLevel level = KeystoreLevel.account;
  string accountId;
  string applicationId; /// levels application and subscription
  string subscriptionId; /// level subscription
  string content; /// sealed: PEM text or base64 of the binary file
  string password; /// sealed: the password that opens the file ("" if none)
  string fingerprint; /// SHA-256 of the file (hex, ":" separated)
  long sizeBytes; /// size of the file
  long fileEntries = -1; /// entries the file declares (JKS, JCEKS header; PEM blocks); -1 = unknown (PKCS#12)
  KeystoreStatus status = KeystoreStatus.active;
  long lookups; /// number of lookups and downloads
  long lastLookupAt; /// std time

  bool isActive() const {
    return status == KeystoreStatus.active;
  }

  bool hasPassword() const {
    return password.length > 0;
  }

  /// The owner of the name on its level: "acme", "acme/shop", "acme/shop/s1".
  string owner() const {
    final switch (level) {
    case KeystoreLevel.account:
      return accountId;
    case KeystoreLevel.application:
      return accountId ~ "/" ~ applicationId;
    case KeystoreLevel.subscription:
      return accountId ~ "/" ~ applicationId ~ "/" ~ subscriptionId;
    }
  }

  /// Is the keystore visible to an application (and subscription) of an account?
  bool visibleTo(string account, string application, string subscription) const {
    if (accountId != account)
      return false;
    final switch (level) {
    case KeystoreLevel.account:
      return true;
    case KeystoreLevel.application:
      return application.length && applicationId == application;
    case KeystoreLevel.subscription:
      return application.length && subscription.length && applicationId == application
        && subscriptionId == subscription;
    }
  }

  void validate() const {
    requireId(id.value, "keystoreId");
    requireKeystoreName(name);
    requireMaxLength(description, 1000, "description");
    requireId(accountId, "accountId");
    final switch (level) {
    case KeystoreLevel.account:
      if (applicationId.length)
        throw KstException.invalid("error.levelForbids", "@field.applicationId", "@level.application");
      if (subscriptionId.length)
        throw KstException.invalid("error.levelForbids", "@field.subscriptionId", "@level.subscription");
      break;
    case KeystoreLevel.application:
      requireId(applicationId, "applicationId");
      if (subscriptionId.length)
        throw KstException.invalid("error.levelForbids", "@field.subscriptionId", "@level.subscription");
      break;
    case KeystoreLevel.subscription:
      requireId(applicationId, "applicationId");
      requireId(subscriptionId, "subscriptionId");
      break;
    }
    requireText(content, "content");
  }
}

///
unittest {
  Keystore k;
  k.id = KeystoreId("erp");
  k.name = "erp-client.p12";
  k.accountId = "acme";
  assert(failsWith(KstErrorKind.invalid, () { k.validate(); }), "content required");
  k.content = "enc:v1:x";
  k.validate();
  assert(k.owner == "acme" && k.isActive && !k.hasPassword);
  assert(k.visibleTo("acme", "", "") && k.visibleTo("acme", "shop", "s1") && !k.visibleTo("other", "", ""));
  k.applicationId = "shop";
  assert(failsWith(KstErrorKind.invalid, () { k.validate(); }), "application without the level");
  k.level = KeystoreLevel.application;
  k.validate();
  assert(k.owner == "acme/shop" && k.visibleTo("acme", "shop", "") && !k.visibleTo("acme", "crm", ""));
  k.level = KeystoreLevel.subscription;
  assert(failsWith(KstErrorKind.invalid, () { k.validate(); }), "subscription needs its id");
  k.subscriptionId = "s1";
  k.validate();
  assert(k.owner == "acme/shop/s1" && k.visibleTo("acme", "shop", "s1") && !k.visibleTo("acme", "shop", "s2"));
  k.name = "a b";
  assert(failsWith(KstErrorKind.invalid, () { k.validate(); }));
}
