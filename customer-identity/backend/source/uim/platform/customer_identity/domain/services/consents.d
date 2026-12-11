/// Consent rules: which statements a customer still has to agree to
/// (required, active statements whose consent is missing, outdated,
/// expired or withdrawn) and when a grant expires.
module uim.platform.customer_identity.domain.services.consents;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// The ids of the required, active statements without a valid grant.
string[] pendingConsents(const ConsentStatement[] statements, const ConsentRecord[] records, long now) {
  string[] pending;
  foreach (s; statements) {
    if (!s.required || !s.active)
      continue;
    ConsentRecord r;
    foreach (x; records)
      if (x.statementId == s.id.value)
        r = cast(ConsentRecord) x;
    if (consentStateOf(s, r, now) != ConsentState.granted)
      pending ~= s.id.value;
  }
  return pending;
}

/// The expiry of a grant given now (0 = does not expire).
long consentExpiry(const ConsentStatement s, long now) pure {
  return s.validDays > 0 ? plusDays(now, s.validDays) : 0;
}

///
unittest {
  ConsentStatement terms, news;
  terms.id = ConsentStatementId("terms");
  terms.required = true;
  terms.version_ = "2.0.0";
  news.id = ConsentStatementId("news");
  ConsentRecord r;
  r.id = ConsentRecordId("r");
  r.statementId = "terms";
  r.statementVersion = "1.0.0";
  assert(pendingConsents([terms, news], [r], 1) == ["terms"], "outdated");
  r.statementVersion = "2.0.0";
  assert(pendingConsents([terms, news], [r], 1).length == 0);
  assert(pendingConsents([terms], [], 1) == ["terms"], "missing");
  news.validDays = 1;
  assert(consentExpiry(news, 0) == hnsecsPerDayL && consentExpiry(terms, 5) == 0);
}
