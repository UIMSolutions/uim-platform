/// A consent statement: the versioned text a customer agrees to (terms of
/// service, privacy statement, marketing permission, …). A new version
/// makes the earlier grants outdated; required statements must be granted
/// at registration and again after a new version (re-consent at the next
/// login). validDays > 0: grants expire after that many days.
module uim.platform.customer_identity.domain.entities.consent_statement;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct ConsentStatement {
  mixin TenantEntity!ConsentStatementId;

  string name;
  string description;
  ConsentType consentType = ConsentType.termsOfService;
  LegalBasis legalBasis = LegalBasis.consent;
  string version_ = "1.0.0";
  string documentUrl;
  string text; /// the statement shown to the customer
  bool required; /// needed to register and to log in
  bool active = true;
  long validDays; /// 0 = grants do not expire

  void validate() const {
    requireId(id.value, "statementId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireSemVer(version_);
    requireUrl(documentUrl, "documentUrl");
    requireMaxLength(text, 20_000, "text");
    requireRange(validDays, 0, 3650, "validDays");
    if (required && !active)
      throw CidException.invalid("error.requiredInactive", id.value);
  }
}

///
unittest {
  ConsentStatement s;
  s.id = ConsentStatementId("terms");
  s.name = "Terms of service";
  s.validate();
  s.required = true;
  s.active = false;
  assert(failsWith(CidErrorKind.invalid, () { s.validate(); }));
  s.active = true;
  s.version_ = "2";
  assert(failsWith(CidErrorKind.invalid, () { s.validate(); }));
}
