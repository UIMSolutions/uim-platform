/// A login session of a customer. The session token is returned once (at
/// the login); only its SHA-256 hash is stored, so a leaked database does
/// not reveal usable tokens. Sessions end by their lifetime (expired), by
/// logout, by customer care or when the customer is locked (revoked).
module uim.platform.customer_identity.domain.entities.customer_session;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct CustomerSession {
  mixin TenantEntity!CustomerSessionId;

  CustomerId customerId;
  string tokenHash; /// SHA-256 (hex) of the session token
  LoginMethod method = LoginMethod.password;
  string providerId; /// identity provider of a social or federated login
  string ipAddress;
  string userAgent;
  string device;
  long startedAt;
  long expiresAt;
  long lastSeenAt;
  long endedAt;
  SessionStatus status = SessionStatus.active;
  string endReason;

  bool isActiveAt(long now) const {
    return status == SessionStatus.active && expiresAt > now;
  }

  /// End the session (revoked or expired) once.
  bool end(SessionStatus how, long now, string reason) {
    if (status != SessionStatus.active)
      return false;
    status = how;
    endedAt = now;
    endReason = reason;
    return true;
  }

  void validate() const {
    requireId(customerId.value, "customerId");
    requireText(tokenHash, "token");
    requireMaxLength(ipAddress, 64, "ipAddress");
    requireMaxLength(userAgent, 512, "userAgent");
    requireMaxLength(device, 200, "device");
  }
}

///
unittest {
  CustomerSession s;
  s.customerId = CustomerId("c1");
  s.tokenHash = "abc";
  s.expiresAt = 100;
  s.validate();
  assert(s.isActiveAt(99) && !s.isActiveAt(100));
  assert(s.end(SessionStatus.revoked, 50, "logout") && !s.end(SessionStatus.expired, 60, "x"));
  assert(!s.isActiveAt(51) && s.endedAt == 50);
}
