/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A service binding: credentials of an instance handed to an application
/// (a Redis ACL user with a generated password). The password is generated
/// by the service, never part of a list or a log entry, and only returned
/// by the credentials action (Operate). Rotation replaces it; a revoked or
/// expired binding no longer grants access.
module uim.platform.redis.domain.entities.service_binding;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

struct ServiceBinding {
  mixin TenantEntity!ServiceBindingId;

  ServiceInstanceId instanceId;
  string name; /// DNS label, unique per instance ("orders-app")
  string appName; /// the consuming application
  string description;
  BindingStatus status = BindingStatus.active;
  string username; /// Redis ACL user ("orders-app")
  string password; /// generated secret (never in rows or logs)
  long expiresAt; /// 0 = no expiry
  long rotatedAt; /// last credential rotation
  long revokedAt;

  bool isExpiredAt(long now) const {
    return expiresAt > 0 && expiresAt <= now;
  }

  /// Grants access now: active and not expired.
  bool isUsableAt(long now) const {
    return status == BindingStatus.active && !isExpiredAt(now);
  }

  void validate() const {
    requireId(id.value, "bindingId");
    if (instanceId.isNull)
      throw RdsException.invalid("error.required", "@field.instanceId");
    requireDnsLabel(name);
    requireText(appName, "appName");
    requireMaxLength(appName, 100, "appName");
    requireMaxLength(description, 2000, "description");
    requireDnsLabel(username, "username");
    if (password.length < 16)
      throw RdsException.invalid("error.required", "@field.password");
  }
}

/// A connection URI of the credentials (redis:// or rediss:// with TLS).
string redisUri(string username, string password, string host, ushort port, bool tls) {
  return (tls ? "rediss://" : "redis://") ~ username ~ ":" ~ password ~ "@" ~ host ~ ":" ~ port.to!string;
}

///
unittest {
  ServiceBinding b;
  b.id = ServiceBindingId("b1");
  b.instanceId = ServiceInstanceId("i1");
  b.name = "orders-app";
  b.appName = "Orders";
  b.username = "orders-app";
  assert(failsWith(RdsErrorKind.invalid, () { b.validate(); }), "password required");
  b.password = "0123456789abcdef0123";
  b.validate();
  assert(b.isUsableAt(10));
  b.expiresAt = 10;
  assert(b.isExpiredAt(10) && !b.isUsableAt(10));
  assert(redisUri("u", "p", "h", 6380, true) == "rediss://u:p@h:6380");
}
