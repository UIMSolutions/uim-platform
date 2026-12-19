/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A key entry of a keystore: a trusted certificate, an own certificate
/// (chain), a private key or a secret key under an alias that is unique in
/// its keystore (case insensitive, as in Java keystores). For certificates
/// in PEM or DER the details are read on import (subject, issuer, serial
/// number, validity, SHA-256 fingerprint, chain length); for keys the
/// algorithm and an optional validity are entered. The content is stored
/// sealed and only returned by lookups.
module uim.platform.keystore.domain.entities.key_entry;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// Largest content of an entry.
enum size_t maxEntryBytes = 64 * 1024;

struct KeyEntry {
  mixin TenantEntity!KeyEntryId;

  KeystoreId keystoreId;
  string alias_; /// unique per keystore (case insensitive)
  string description;
  KeyEntryType entryType = KeyEntryType.trustedCertificate;
  EntryFormat format_ = EntryFormat.pem;
  string content; /// sealed: PEM text or base64 (DER, raw secret keys)
  string keyAlgorithm; /// "RSA 2048", "EC P-256", "AES-256" (keys; certificates: "")
  string subject;
  string issuer;
  string serialNumber;
  string fingerprint; /// SHA-256 of the DER certificate or of the key (hex, ":" separated)
  long chainLength; /// certificates of a PEM chain (certificates; 0 for keys)
  long validFrom; /// std time, 0 = unknown
  long validTo; /// std time, 0 = unknown

  /// Validity at a time; expiring within warningDays.
  ValidityStatus statusAt(long now, long warningDays) const {
    if (validTo <= 0 && validFrom <= 0)
      return ValidityStatus.unknown;
    if (validFrom > 0 && now < validFrom)
      return ValidityStatus.notYetValid;
    if (validTo > 0 && now > validTo)
      return ValidityStatus.expired;
    if (validTo > 0 && now > plusDays(validTo, -warningDays))
      return ValidityStatus.expiring;
    return ValidityStatus.valid;
  }

  /// Whole days until the end of the validity (negative: expired; 0 if unknown).
  long daysLeft(long now) const {
    if (validTo <= 0)
      return 0;
    auto diff = validTo - now;
    return diff >= 0 ? diff / hnsecsPerDayL : -((-diff + hnsecsPerDayL - 1) / hnsecsPerDayL);
  }

  void validate() const {
    requireId(id.value, "entryId");
    requireId(keystoreId.value, "keystoreId");
    requireAlias(alias_);
    requireMaxLength(description, 1000, "description");
    requireText(content, "content");
    requireMaxLength(keyAlgorithm, 100, "keyAlgorithm");
    requireMaxLength(subject, 1000, "subject");
    requireMaxLength(issuer, 1000, "issuer");
    requireMaxLength(serialNumber, 128, "serialNumber");
    if (validFrom > 0 && validTo > 0 && validTo < validFrom)
      throw KstException.invalid("error.validityOrder");
  }
}

///
unittest {
  auto now = parseIsoTime("2026-06-01");
  KeyEntry e;
  e.id = KeyEntryId("e1");
  e.keystoreId = KeystoreId("erp");
  e.alias_ = "erp-server";
  assert(failsWith(KstErrorKind.invalid, () { e.validate(); }), "content required");
  e.content = "enc:v1:x";
  e.validate();
  assert(e.statusAt(now, 30) == ValidityStatus.unknown);
  e.validTo = parseIsoTime("2026-06-20");
  assert(e.statusAt(now, 30) == ValidityStatus.expiring && e.daysLeft(now) == 19);
  assert(e.statusAt(now, 7) == ValidityStatus.valid);
  e.validFrom = parseIsoTime("2026-07-01");
  assert(failsWith(KstErrorKind.invalid, () { e.validate(); }), "validity order");
  e.validFrom = parseIsoTime("2026-01-01");
  assert(e.statusAt(parseIsoTime("2026-07-01"), 30) == ValidityStatus.expired);
  assert(e.daysLeft(parseIsoTime("2026-06-21")) == -1);
  assert(e.statusAt(parseIsoTime("2025-12-01"), 30) == ValidityStatus.notYetValid);
  e.alias_ = "a b";
  assert(failsWith(KstErrorKind.invalid, () { e.validate(); }));
}
