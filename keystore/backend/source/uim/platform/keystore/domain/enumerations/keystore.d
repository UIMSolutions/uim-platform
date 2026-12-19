/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_"
/// insensitive). Formats and levels use the names of the SAP BTP Keystore
/// Service ("jks", "p12", "subscription").
module uim.platform.keystore.domain.enumerations.keystore;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// File format of a keystore.
enum KeystoreFormat : string {
  jks = "jks", /// Java KeyStore (binary, base64 in the API)
  jceks = "jceks", /// Java Cryptography Extension KeyStore (binary)
  p12 = "p12", /// PKCS#12 (binary)
  pem = "pem" /// Privacy Enhanced Mail (text: certificates and keys)
}

/// Where a keystore is available; a lookup searches subscription →
/// application → account (the most specific wins).
enum KeystoreLevel : string {
  account = "account", /// shared by every application of the account
  application = "application", /// one application
  subscription = "subscription" /// one subscription of an application (multi-tenant applications)
}

/// Disabled keystores are not found by lookups.
enum KeystoreStatus : string {
  active = "active",
  disabled = "disabled"
}

/// Kind of a key entry (the entry types of a Java keystore).
enum KeyEntryType : string {
  trustedCertificate = "trustedCertificate", /// a certificate of someone else to trust
  privateKey = "privateKey", /// an own private key
  certificate = "certificate", /// an own certificate (chain) belonging to a private key
  secretKey = "secretKey" /// a symmetric key (AES, HMAC)
}

/// Encoding of the content of a key entry.
enum EntryFormat : string {
  pem = "pem", /// text, "-----BEGIN …-----"
  der = "der" /// binary (base64 in the API)
}

/// Validity of a key entry (computed from validFrom / validTo).
enum ValidityStatus : string {
  valid = "valid",
  expiring = "expiring", /// within certificateWarningDays
  expired = "expired",
  notYetValid = "notYetValid",
  unknown = "unknown" /// no validity known (keys without dates)
}

/// Subscription plan of a tenant (default quotas).
enum TenantPlan : string {
  free = "free",
  standard = "standard",
  enterprise = "enterprise"
}

/// A suspended tenant cannot log in or call the service.
enum TenantStatus : string {
  active = "active",
  suspended = "suspended"
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, tenants, log purge
  configuration = "configuration", /// keystores, entries, passwords
  operation = "operation", /// lookups, downloads, password reads
  system = "system" /// start, demo content, housekeeping
}

/// Binary formats travel as base64; PEM as text.
bool isBinary(KeystoreFormat f) pure {
  return f != KeystoreFormat.pem;
}

/// Entry types that are certificates (X.509 details are read from them).
bool isCertificate(KeyEntryType t) pure {
  return t == KeyEntryType.trustedCertificate || t == KeyEntryType.certificate;
}

/// Entry types that are key material (secret: never shown, only looked up).
bool isKeyMaterial(KeyEntryType t) pure {
  return t == KeyEntryType.privateKey || t == KeyEntryType.secretKey;
}

/// The levels a lookup searches, most specific first: subscription (if a
/// subscription is given), application (if an application is given), account.
KeystoreLevel[] lookupOrder(string applicationId, string subscriptionId) pure {
  KeystoreLevel[] levels;
  if (subscriptionId.length && applicationId.length)
    levels ~= KeystoreLevel.subscription;
  if (applicationId.length)
    levels ~= KeystoreLevel.application;
  levels ~= KeystoreLevel.account;
  return levels;
}

///
unittest {
  assert(isBinary(KeystoreFormat.p12) && !isBinary(KeystoreFormat.pem));
  assert(isCertificate(KeyEntryType.trustedCertificate) && !isCertificate(KeyEntryType.secretKey));
  assert(isKeyMaterial(KeyEntryType.privateKey) && !isKeyMaterial(KeyEntryType.certificate));
  with (KeystoreLevel) {
    assert(lookupOrder("app", "sub") == [subscription, application, account]);
    assert(lookupOrder("app", "") == [application, account]);
    assert(lookupOrder("", "sub") == [account], "a subscription belongs to an application");
  }
  assert(cast(string) KeystoreFormat.jceks == "jceks");
}
