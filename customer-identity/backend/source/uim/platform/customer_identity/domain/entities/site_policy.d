/// The site policy of a tenant: password rules, e-mail verification,
/// multi-factor authentication, session lifetime, lockout after failed
/// logins, social login, open registration, minimum age and the retention
/// of pending customers and customer activity. A tenant can keep several
/// policies; exactly one is active (the first one created is activated).
module uim.platform.customer_identity.domain.entities.site_policy;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct SitePolicy {
  mixin TenantEntity!SitePolicyId;

  string name;
  string description;
  bool active;
  long passwordMinLength = 10;
  PasswordStrength passwordStrength = PasswordStrength.medium;
  bool emailVerificationRequired = true;
  long verificationHours = 72; /// lifetime of verification and reset codes
  bool mfaRequired;
  MfaMethod mfaMethod = MfaMethod.none;
  long sessionMinutes = 1440;
  long maxLoginAttempts = 5; /// 0 = no lockout
  long lockoutMinutes = 15;
  bool captchaEnabled;
  bool socialLoginEnabled = true;
  bool registrationOpen = true;
  long minimumAge = 16; /// 0 = no check
  long pendingDays = 7; /// unverified customers are removed afterwards (0 = keep)
  long eventRetentionDays = 365; /// customer activity is purged afterwards

  void validate() const {
    requireId(id.value, "policyId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireRange(passwordMinLength, 8, 128, "passwordMinLength");
    requireRange(verificationHours, 1, 720, "verificationHours");
    requireRange(sessionMinutes, 5, 525_600, "sessionMinutes");
    requireRange(maxLoginAttempts, 0, 100, "maxLoginAttempts");
    requireRange(lockoutMinutes, 1, 10_080, "lockoutMinutes");
    requireRange(minimumAge, 0, 21, "minimumAge");
    requireRange(pendingDays, 0, 365, "pendingDays");
    requireRange(eventRetentionDays, 1, 3650, "eventRetentionDays");
    if (mfaRequired && mfaMethod == MfaMethod.none)
      throw CidException.invalid("error.mfaMethod");
  }
}

/// The rules of a policy before any policy exists (and in tests).
SitePolicy defaultSitePolicy() {
  SitePolicy p;
  p.id = SitePolicyId("default");
  p.name = "Default";
  p.description = "Standard rules for customer accounts";
  p.active = true;
  return p;
}

///
unittest {
  auto p = defaultSitePolicy();
  p.validate();
  p.mfaRequired = true;
  assert(failsWith(CidErrorKind.invalid, () { p.validate(); }));
  p.mfaMethod = MfaMethod.totp;
  p.passwordMinLength = 4;
  assert(failsWith(CidErrorKind.invalid, () { p.validate(); }));
}
