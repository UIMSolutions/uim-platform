/// The consent of a customer to a statement (GDPR / CCPA evidence): one
/// record per customer and statement, holding the last decision — the
/// version that was granted, when, from where (source, IP address, locale)
/// and when it was withdrawn.
module uim.platform.customer_identity.domain.entities.consent_record;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct ConsentRecord {
  mixin TenantEntity!ConsentRecordId;

  CustomerId customerId;
  string statementId;
  string statementVersion; /// the version that was granted
  ConsentStatus status = ConsentStatus.granted;
  ConsentSource source = ConsentSource.profile;
  long grantedAt;
  long withdrawnAt;
  long expiresAt; /// 0 = does not expire
  string ipAddress;
  string locale;
  string note;

  void validate() const {
    requireId(customerId.value, "customerId");
    requireId(statementId, "statementId");
    requireMaxLength(ipAddress, 64, "ipAddress");
    requireMaxLength(note, 1000, "note");
  }
}

/// The state of a customer's consent to a statement at a time.
ConsentState consentStateOf(const ConsentStatement s, const ConsentRecord r, long now) {
  if (r.isNull)
    return ConsentState.missing;
  if (r.status == ConsentStatus.withdrawn)
    return ConsentState.withdrawn;
  if (r.expiresAt > 0 && r.expiresAt <= now)
    return ConsentState.expired;
  if (compareSemVer(r.statementVersion, s.version_) < 0)
    return ConsentState.outdated;
  return ConsentState.granted;
}

///
unittest {
  ConsentStatement s;
  s.version_ = "2.0.0";
  ConsentRecord r;
  assert(consentStateOf(s, r, 1) == ConsentState.missing);
  r.id = ConsentRecordId("r1");
  r.statementVersion = "1.0.0";
  assert(consentStateOf(s, r, 1) == ConsentState.outdated);
  r.statementVersion = "2.0.0";
  assert(consentStateOf(s, r, 1) == ConsentState.granted);
  r.expiresAt = 10;
  assert(consentStateOf(s, r, 10) == ConsentState.expired);
  r.status = ConsentStatus.withdrawn;
  assert(consentStateOf(s, r, 1) == ConsentState.withdrawn);
}
