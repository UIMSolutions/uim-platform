/// A customer (consumer) of the sites and apps of a tenant — the identity
/// that registers, logs in, links social accounts and gives consents
/// (customer identity and access management, B2C).
///
/// The e-mail address is the login name (unique per tenant, lowercase).
/// Passwords, verification codes and reset codes are stored as hashes only.
/// Failed logins lock the customer temporarily (site policy); customer care
/// can lock (status locked) and disable accounts. Custom attributes of the
/// progressive profiling live in profileData (a JSON object).
module uim.platform.customer_identity.domain.entities.customer;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct Customer {
  mixin TenantEntity!CustomerId;

  string email; /// login name (lowercase)
  string firstName;
  string lastName;
  string phone;
  string locale = "en";
  string country; /// ISO 3166-1 alpha-2
  string birthDate; /// ISO date ("" = unknown)
  Gender gender = Gender.unspecified;
  string[] segments; /// marketing segments ("vip", "newsletter")
  string profileData; /// custom attributes: JSON object text
  CustomerStatus status = CustomerStatus.pending;
  RegistrationSource source = RegistrationSource.site;
  string passwordHash; /// "" = social or federated only (never exposed)
  long passwordChangedAt;
  bool emailVerified;
  long emailVerifiedAt;
  string verificationHash; /// hash of the pending e-mail verification code
  long verificationExpiresAt;
  string resetHash; /// hash of the pending password reset code
  long resetExpiresAt;
  int failedLogins;
  long lockedUntil; /// temporary lock after too many failed logins (std time)
  string lockReason;
  long lastLoginAt;
  string lastLoginIp;
  long loginCount;

  /// "Ada Lovelace", or the e-mail address.
  string fullName() const {
    auto n = (firstName.strip ~ " " ~ lastName.strip).strip;
    return n.length ? n : email;
  }

  bool hasPassword() const {
    return passwordHash.length > 0;
  }

  bool isTemporarilyLockedAt(long now) const {
    return lockedUntil > now;
  }

  /// Can the customer log in now (status active, not temporarily locked)?
  bool canLoginAt(long now) const {
    return status == CustomerStatus.active && !isTemporarilyLockedAt(now);
  }

  /// Count a failed login; lock for lockSeconds after maxFailures. Returns
  /// true if this failure locked the account.
  bool recordFailure(long now, int maxFailures, long lockSeconds) {
    failedLogins++;
    if (maxFailures > 0 && failedLogins >= maxFailures) {
      lockedUntil = plusSeconds(now, lockSeconds);
      failedLogins = 0;
      return true;
    }
    return false;
  }

  void recordLogin(long now, string ip) {
    failedLogins = 0;
    lockedUntil = 0;
    lastLoginAt = now;
    lastLoginIp = ip;
    loginCount++;
  }

  void validate() const {
    requireText(email, "email");
    if (!isValidEmail(email))
      throw CidException.invalid("error.invalidEmail", email);
    requireMaxLength(firstName, 100, "firstName");
    requireMaxLength(lastName, 100, "lastName");
    requirePhone(phone);
    requireLocale(locale);
    requireCountry(country);
    birthDateTime(birthDate, 0);
    requireLabels(segments);
    requireMaxLength(profileData, 16_000, "profileData");
    requireJsonObject(profileData, "profileData");
    requireMaxLength(lockReason, 500, "lockReason");
  }
}

///
unittest {
  Customer c;
  c.id = CustomerId("c1");
  c.email = "ada@example.com";
  c.validate();
  assert(c.fullName == "ada@example.com" && !c.canLoginAt(1), "pending");
  c.firstName = "Ada";
  c.lastName = "Lovelace";
  c.status = CustomerStatus.active;
  assert(c.fullName == "Ada Lovelace" && c.canLoginAt(1));
  assert(!c.recordFailure(100, 3, 60) && !c.recordFailure(100, 3, 60) && c.recordFailure(100, 3, 60));
  assert(!c.canLoginAt(100) && c.canLoginAt(plusSeconds(100, 61)) && c.failedLogins == 0);
  c.recordLogin(200, "10.0.0.1");
  assert(c.canLoginAt(200) && c.loginCount == 1 && c.lastLoginIp == "10.0.0.1");
  c.country = "Germany";
  assert(failsWith(CidErrorKind.invalid, () { c.validate(); }));
  c.country = "DE";
  c.profileData = "[]";
  assert(failsWith(CidErrorKind.invalid, () { c.validate(); }));
}
