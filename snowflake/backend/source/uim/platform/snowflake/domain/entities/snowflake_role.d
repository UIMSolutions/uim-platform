/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A role inside a Snowflake account with its privileges — not to be confused
/// with the roles of this service (Role: users and scopes).
module uim.platform.snowflake.domain.entities.snowflake_role;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct SnowflakeRole {
  mixin TenantEntity!SnowflakeRoleId;

  SnowflakeAccountId accountId;
  string name;
  string description;
  string[] privileges; /// PrivilegeType values
  bool active = true;
  string metadata; /// JSON object as text

  void validate() const {
    requireId(accountId.value, "accountId");
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    foreach (p; privileges)
      parseDomainEnum!PrivilegeType(p, "privileges");
    requireJson(metadata, JsonKind.object, "metadata");
  }
}

/// The canonical privileges, without duplicates, in the order of PrivilegeType.
string[] normalizePrivileges(const string[] privileges) {
  auto wanted = privileges.map!(p => parseDomainEnum!PrivilegeType(p, "privileges")).array;
  return domainEnumValues!PrivilegeType.filter!(p => wanted.canFind(cast(PrivilegeType) p)).array;
}

///
unittest {
  assert(normalizePrivileges(["select", "Create_Table", "USAGE", "SELECT"]) == ["USAGE", "SELECT", "CREATE TABLE"]);
  assert(failsWith(SnowflakeErrorKind.invalid, () { normalizePrivileges(["OWNERSHIP"]); }));
}
