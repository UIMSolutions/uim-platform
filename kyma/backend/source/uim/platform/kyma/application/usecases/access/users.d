/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Interactor: user administration. Administrators can neither grant scopes they do
/// not hold nor touch accounts that are more powerful than their own, and a
/// tenant always keeps an administrator.
module uim.platform.kyma.application.usecases.access.users;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class ManageUsersUseCase : AccessInteractor, IManageUsersUseCase {
  protected ICredentialService credentials;
  protected AccessPolicy policy;

  this(KymaRepositories repos, IKymaEventPublisher publisher, ITenantDirectory directory,
      ICredentialService credentials, AccessPolicy policy) {
    super(repos, publisher, directory);
    this.credentials = credentials;
    this.policy = policy;
  }

  UserAccount[] list(KymaCaller caller) {
    caller.require(userAdminScope);
    return repos.users.findByTenant(caller.tenantId).sort!((a, b) => a.id.value < b.id.value).array;
  }

  UserAccount get(KymaCaller caller, UserAccountId id) {
    caller.require(userAdminScope);
    auto user = repos.users.findById(caller.tenantId, id);
    if (user.isNull)
      throw new KymaNotFoundException("User '" ~ idText(id) ~ "' not found");
    return user;
  }

  UserAccount create(KymaCaller caller, string id, UserSpec spec, string password, out string initialPassword) {
    caller.require(userAdminScope);
    auto name = id.strip.toLower;
    validateAccessId("The user name", name);
    ensureState(repos.users.findById(caller.tenantId, UserAccountId(name)).isNull,
      "A user named '" ~ name ~ "' already exists");
    auto user = UserAccount(caller.tenantId, UserAccountId(name), caller.userId);
    assignMatching(user, spec);
    if (user.displayName.strip.length == 0)
      user.displayName = name;
    check(caller, user);
    initialPassword = setInitialPassword(user, password);
    repos.users.save(user);
    publish("kyma.user.created", caller, name, user.displayName);
    return user;
  }

  UserAccount update(KymaCaller caller, UserAccountId id, UserSpec spec) {
    auto user = getCovered(caller, id);
    auto lockChanged = user.locked != spec.locked;
    assignMatching(user, spec);
    check(caller, user);
    if (user.locked && isSelf(caller, id))
      throw new KymaConflictException("You cannot lock your own account").withCode("OwnAccount");
    if (lockChanged && user.locked)
      user.securityStamp = credentials.randomSecret(); // ends the sessions
    requireAdministratorWith(user);
    user.update(caller.userId);
    repos.users.update(user);
    if (lockChanged && user.locked)
      publish("kyma.user.locked", caller, id.value, user.displayName);
    return user;
  }

  string resetPassword(KymaCaller caller, UserAccountId id, string password) {
    auto user = getCovered(caller, id);
    if (isSelf(caller, id))
      throw new KymaConflictException("Use the password change for your own account").withCode("OwnAccount");
    auto result = setInitialPassword(user, password);
    user.lockedUntil = 0;
    user.failedLogins = 0;
    user.update(caller.userId);
    repos.users.update(user);
    return result;
  }

  UserAccount unlock(KymaCaller caller, UserAccountId id) {
    auto user = getCovered(caller, id);
    user.locked = false;
    user.lockedUntil = 0;
    user.failedLogins = 0;
    user.update(caller.userId);
    repos.users.update(user);
    return user;
  }

  void remove(KymaCaller caller, UserAccountId id) {
    auto user = getCovered(caller, id);
    if (isSelf(caller, id))
      throw new KymaConflictException("You cannot delete your own account").withCode("OwnAccount");
    requireAdministrator(caller.tenantId, repos.roles.findByTenant(caller.tenantId),
      repos.users.findByTenant(caller.tenantId).filter!(u => u.id != id).array);
    repos.users.remove(user);
    publish("kyma.user.deleted", caller, id.value, user.displayName);
  }

  protected static bool isSelf(KymaCaller caller, UserAccountId id) {
    return idText(caller.userId) == idText(id);
  }

  /// The user, provided that the caller holds all of its scopes.
  protected UserAccount getCovered(KymaCaller caller, UserAccountId id) {
    auto user = get(caller, id);
    requireCover(caller, user.roles);
    return user;
  }

  protected void requireCover(KymaCaller caller, const string[] roles) {
    if (!caller.covers(scopesOf(caller.tenantId, roles)))
      throw new KymaForbiddenException("The roles include permissions you do not have").withCode("ExceedsPermissions");
  }

  protected void check(KymaCaller caller, ref UserAccount user) {
    validateProfile(user);
    validate(user.roles.length > 0, "Assign at least one role");
    foreach (r; user.roles)
      validate(isValidAccessId(r) && !repos.roles.findById(caller.tenantId, RoleId(r)).isNull,
        "Role '" ~ r ~ "' does not exist");
    requireCover(caller, user.roles);
  }

  protected void requireAdministratorWith(UserAccount changed) {
    auto users = repos.users.findByTenant(changed.tenantId).map!(u => u.id == changed.id ? changed : u).array;
    requireAdministrator(changed.tenantId, repos.roles.findByTenant(changed.tenantId), users);
  }

  protected string setInitialPassword(ref UserAccount user, string password) {
    auto initial = password.length > 0 ? password : credentials.randomSecret(12);
    validatePassword(initial, policy.minPasswordLength, user.id.value);
    user.passwordHash = credentials.hash(initial);
    user.securityStamp = credentials.randomSecret();
    user.mustChangePassword = true;
    return initial;
  }
}
