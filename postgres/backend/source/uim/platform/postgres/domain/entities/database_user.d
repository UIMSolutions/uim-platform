/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A user inside a database instance with its roles — not to be confused with
/// the users of this service (UserAccount). No password is kept here.
module uim.platform.postgres.domain.entities.database_user;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct DatabaseUser {
  mixin TenantEntity!DatabaseUserId;

  ServiceInstanceId instanceId;
  string username;
  string[] roles; /// DatabaseRole values
  DatabaseUserStatus status = DatabaseUserStatus.active;

  void validate() const {
    requireId(instanceId.value, "instanceId");
    requireSqlName(username, "username");
    if (roles.length == 0)
      throw PostgresException.invalid("error.required", "@field.roles");
  }
}

///
unittest {
  DatabaseUser u;
  u.instanceId = ServiceInstanceId("orders");
  u.username = "reporting";
  assert(failsWith(PostgresErrorKind.invalid, () { u.validate(); }), "a role is required");
  u.roles = ["readonly"];
  u.validate();
  u.username = "1st";
  assert(failsWith(PostgresErrorKind.invalid, () { u.validate(); }));
}
