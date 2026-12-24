/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain the roles inside the Snowflake accounts.
module uim.platform.snowflake.application.usecases.snowflake_roles;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class ManageSnowflakeRolesUseCase : ResourceInteractor!(SnowflakeRole, SnowflakeRoleId, SnowflakeRoleInput), IManageSnowflakeRoles {
  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISnowflakeRepository!(SnowflakeRole, SnowflakeRoleId) store() {
    return repos.snowflakeRoles;
  }

  protected override string term() {
    return "snowflakeRole";
  }

  protected override string eventPrefix() {
    return term;
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override string[] immutableAttributes() {
    return ["accountId"];
  }

  protected override SnowflakeRoleInput toInput(const SnowflakeRole e) {
    return inputOf!SnowflakeRoleInput(e);
  }

  protected override void fromInput(TenantId t, ref SnowflakeRole e, SnowflakeRoleInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    e.privileges = normalizePrivileges(e.privileges);
    if (creating)
      accountOf(t, e.accountId.value);
  }

  protected override void beforeSave(TenantId t, ref SnowflakeRole e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.snowflakeRoles.findByReference(t, "accountId", e.accountId.value), e, "snowflakeRole");
  }
}
