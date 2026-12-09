/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A certificate of the destinations: a keystore (own key and certificate
/// for client certificate authentication) or a truststore (certificates of
/// remote systems). PEM and DER certificates are read on upload (subject,
/// issuer, serial number, validity, SHA-256 fingerprint); for binary
/// keystores (PKCS#12, JKS) these details are entered. The content and its
/// password are stored sealed and only returned by lookups.
module uim.platform.destination.domain.entities.certificate;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

enum size_t maxCertificateBytes = 64 * 1024;

struct Certificate {
  mixin TenantEntity!CertificateId;

  string name; /// unique per tenant (the file name in SAP BTP, e.g. "erp.p12")
  string description;
  CertificateKind kind = CertificateKind.keystore;
  CertificateFormat format_ = CertificateFormat.pem;
  string content; /// sealed: PEM text or base64
  string password; /// sealed (keystores)
  string subject;
  string issuer;
  string serialNumber;
  string fingerprint; /// SHA-256 of the DER certificate (hex, ":" separated)
  long validFrom; /// std time, 0 = unknown
  long validTo; /// std time, 0 = unknown

  /// Validity at a time; expiring within warningDays.
  CertificateStatus statusAt(long now, long warningDays) const {
    if (validTo <= 0 && validFrom <= 0)
      return CertificateStatus.unknown;
    if (validFrom > 0 && now < validFrom)
      return CertificateStatus.notYetValid;
    if (validTo > 0 && now > validTo)
      return CertificateStatus.expired;
    if (validTo > 0 && now > plusDays(validTo, -warningDays))
      return CertificateStatus.expiring;
    return CertificateStatus.valid;
  }

  /// Whole days until the end of the validity (negative: expired; 0 if unknown).
  long daysLeft(long now) const {
    if (validTo <= 0)
      return 0;
    auto diff = validTo - now;
    return diff >= 0 ? diff / hnsecsPerDayL : -((-diff + hnsecsPerDayL - 1) / hnsecsPerDayL);
  }

  bool isUsable(long now) const {
    auto s = statusAt(now, 0);
    return s == CertificateStatus.valid || s == CertificateStatus.unknown;
  }

  void validate() const {
    requireId(id.value, "certificateId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    if (name.canFind('/') || name.canFind('\\'))
      throw DstException.invalid("error.invalidFileName", name);
    requireMaxLength(description, 1000, "description");
    requireText(content, "content");
    requireMaxLength(subject, 1000, "subject");
    requireMaxLength(issuer, 1000, "issuer");
    requireMaxLength(serialNumber, 128, "serialNumber");
    if (validFrom > 0 && validTo > 0 && validTo < validFrom)
      throw DstException.invalid("error.validityOrder");
  }
}

///
unittest {
  auto now = parseIsoTime("2026-06-01");
  Certificate c;
  c.id = CertificateId("erp");
  c.name = "erp.p12";
  assert(failsWith(DstErrorKind.invalid, () { c.validate(); }), "content required");
  c.content = "enc:v1:x";
  c.validate();
  assert(c.statusAt(now, 30) == CertificateStatus.unknown && c.isUsable(now));
  c.validTo = parseIsoTime("2026-06-20");
  assert(c.statusAt(now, 30) == CertificateStatus.expiring && c.daysLeft(now) == 19);
  assert(c.statusAt(now, 7) == CertificateStatus.valid);
  c.validFrom = parseIsoTime("2026-07-01");
  assert(failsWith(DstErrorKind.invalid, () { c.validate(); }), "validity order");
  c.validFrom = parseIsoTime("2026-01-01");
  assert(c.statusAt(parseIsoTime("2026-07-01"), 30) == CertificateStatus.expired && !c.isUsable(parseIsoTime("2026-07-01")));
  assert(c.daysLeft(parseIsoTime("2026-06-21")) == -1);
  assert(c.statusAt(parseIsoTime("2025-12-01"), 30) == CertificateStatus.notYetValid);
  c.name = "a/b.p12";
  assert(failsWith(DstErrorKind.invalid, () { c.validate(); }));
}
