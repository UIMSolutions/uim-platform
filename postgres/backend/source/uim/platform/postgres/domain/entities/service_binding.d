/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The access of an application to an instance: its database user, the sslmode
/// and an optional expiry. The endpoint is that of the instance. No password is
/// kept here: the platform hands the credentials to the application.
module uim.platform.postgres.domain.entities.service_binding;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// Bindings that expire within these days are reported.
enum int expiryWarningDays = 7;

struct ServiceBinding {
  mixin TenantEntity!ServiceBindingId;

  ServiceInstanceId instanceId;
  string appId;
  string name;
  string username; /// generated
  SslMode sslMode = SslMode.require;
  long expiresAt; /// 0 = never
  BindingStatus status = BindingStatus.active;

  bool isActive() const {
    return status == BindingStatus.active;
  }

  bool isExpired(long now) const {
    return expiresAt > 0 && expiresAt <= now;
  }

  /// Active, but not much longer.
  bool isExpiring(long now) const {
    return isActive && expiresAt > 0 && expiresAt <= plusDays(now, expiryWarningDays);
  }

  void validate() const {
    requireId(instanceId.value, "instanceId");
    requireText(appId, "appId");
    requireMaxLength(appId, 200, "appId");
    requireName(name);
  }
}

///
unittest {
  ServiceBinding b;
  b.instanceId = ServiceInstanceId("orders");
  b.appId = b.name = "shop";
  b.validate();
  assert(!b.isExpired(long.max) && !b.isExpiring(1), "without an expiry");
  b.expiresAt = plusDays(0, 10);
  assert(!b.isExpiring(plusDays(0, 2)) && b.isExpiring(plusDays(0, 4)) && b.isExpired(plusDays(0, 10)));
  b.appId = "";
  assert(failsWith(PostgresErrorKind.invalid, () { b.validate(); }));
}
