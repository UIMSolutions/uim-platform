/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// User administration. There is always at least one active administrator:
/// the last one can neither be deleted, locked nor lose the Admin scope.
module uim.platform.agentry.application.usecases.manage.users;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageUsersUseCase : ResourceUseCase!UserAccount {
  protected IEntityRepository!Role roles;
  protected IPasswordHasher hasher;
  protected ITenantDirectory tenants;
  protected IAgentryEventPublisher events;
  protected size_t minPasswordLength;

  this(IEntityRepository!UserAccount repo, IEntityRepository!Role roles, IPasswordHasher hasher,
    ITenantDirectory tenants, IAgentryEventPublisher events, size_t minPasswordLength) {
    super(repo);
    this.roles = roles;
    this.hasher = hasher;
    this.tenants = tenants;
    this.events = events;
    this.minPasswordLength = minPasswordLength;
  }

  protected override string label() {
    return "User";
  }

  override UsecaseResult create(UserAccount draft, UserId by) {
    if (draft.id.isNull || !isValidKey(normalizeUserName(draft.id.value)))
      return invalid("the user name may contain letters, digits and . _ @ - (at most 64 characters)");
    draft.id = UserAccountId(normalizeUserName(draft.id.value));
    return super.create(draft, by);
  }

  protected override void prepare(ref UserAccount next, const UserAccount previous, UserId by, ref string[] errors) {
    auto name = next.id.value;
    auto creating = previous.isNull;
    if (next.displayName.strip.length == 0)
      next.displayName = name;
    if (next.email.length && !AgentryValidator.isEmail(next.email))
      errors ~= "email is not a valid e-mail address";
    if (!supportedLanguages.canFind(next.language))
      errors ~= "language must be one of " ~ supportedLanguages.join(", ");
    if (next.roles.length == 0)
      errors ~= "at least one role is required";
    foreach (r; next.roles)
      if (!roles.existsById(next.tenantId, RoleId(r)))
        errors ~= "role '" ~ r ~ "' does not exist";
    if (creating || next.password.length) {
      auto problem = passwordProblem(next.password, name, minPasswordLength);
      if (problem.length)
        errors ~= problem;
    }
    if (errors.length)
      return;

    if (creating) {
      auto quota = tenants.quotaOf(next.tenantId);
      if (TenantQuota.exhausted(quota.users, repo.countByTenant(next.tenantId))) {
        events.publish(AgentryTopics.quotaReached, Json.emptyObject.set("tenantId", next.tenantId.idText)
            .set("subject", "users").set("detail", quota.users.to!string));
        throw new BusinessRuleException("The plan of the tenant allows %d user(s)".format(quota.users));
      }
    } else {
      if (next.locked && !previous.locked && by.idText == name)
        throw new BusinessRuleException("You cannot lock your own user");
      requireAdministrator(next.tenantId, name, next);
    }

    if (next.password.length) {
      next.passwordHash = hasher.hash(next.password);
      next.password = "";
      next.failedLogins = 0;
      next.lockedUntil = 0;
    }
    if (!creating) {
      if (previous.locked && !next.locked) { // unlocking also ends a temporary lock
        next.lockedUntil = 0;
        next.failedLogins = 0;
      }
      if (next.passwordHash != previous.passwordHash || (next.locked && !previous.locked))
        next.sessionVersion = previous.sessionVersion + 1;
    }
  }

  protected override void beforeRemove(const UserAccount entity, UserId by) {
    if (by.idText == entity.id.value)
      throw new BusinessRuleException("You cannot delete your own user");
    requireAdministrator(entity.tenantId, entity.id.value, UserAccount.init);
  }

  /// Reject a change after which the tenant has no active administrator.
  protected void requireAdministrator(TenantId tenantId, string name, const UserAccount replacement) {
    auto allRoles = roles.findByTenant(tenantId);
    bool isAdmin(const UserAccount u) {
      return !u.isNull && !u.locked && effectiveScopes(allRoles, u.roles).canFind(adminScope);
    }

    auto users = repo.findByTenant(tenantId);
    if (users.any!(u => isAdmin(u)) && !isAdmin(replacement) && !users.any!(u => u.id.value != name && isAdmin(u)))
      throw new BusinessRuleException("The tenant needs at least one active administrator");
  }
}
