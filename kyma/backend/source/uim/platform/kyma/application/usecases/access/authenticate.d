/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Interactor: login with the built-in user store, session checks, own password
/// and profile. Every failed login gives the same answer after the same work, so
/// neither tenants nor user names can be probed.
module uim.platform.kyma.application.usecases.access.authenticate;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class AuthenticateUseCase : AccessInteractor, IAuthenticateUseCase {
  protected ICredentialService credentials;
  protected AccessPolicy policy;
  protected string dummyHash;

  this(KymaRepositories repos, IKymaEventPublisher publisher, ITenantDirectory directory,
      ICredentialService credentials, AccessPolicy policy) {
    super(repos, publisher, directory);
    this.credentials = credentials;
    this.policy = policy;
  }

  AccessSession login(LoginRequest r) {
    auto name = r.userName.strip.toLower;
    UserAccount user;
    if (isValidAccessId(name) && !r.tenantId.isNull && directory.isKnown(r.tenantId))
      user = repos.users.findById(r.tenantId, UserAccountId(name));

    auto password = r.password.length <= maxPasswordLength ? r.password : "";
    if (user.isNull) {
      if (dummyHash.length == 0)
        dummyHash = credentials.hash("timing");
      credentials.verify(password, dummyHash);
      throw invalidCredentials();
    }

    auto now = nowStdTime();
    auto matches = credentials.verify(password, user.passwordHash);
    if (user.isLockedAt(now))
      throw invalidCredentials();
    if (!matches) {
      user.recordFailure(now, policy.maxFailedLogins, policy.lockMinutes);
      repos.users.update(user);
      if (user.isLockedAt(now))
        publish("kyma.user.locked", KymaCaller(r.tenantId, UserId("system")), name, user.displayName);
      throw invalidCredentials();
    }
    if (!directory.isActive(r.tenantId))
      throw new KymaForbiddenException("The tenant is suspended").withCode("TenantSuspended");
    auto scopes = scopesOf(r.tenantId, user.roles);
    if (scopes.length == 0)
      throw new KymaForbiddenException("The user has no permissions").withCode("NoPermissions");

    if (credentials.needsRehash(user.passwordHash))
      user.passwordHash = credentials.hash(password);
    user.recordSuccess(now);
    repos.users.update(user);
    return AccessSession(user, scopes);
  }

  AccessSession resume(TenantId tenantId, UserAccountId id, string securityStamp) {
    auto user = tenantId.isNull || id.isNull ? UserAccount.init : repos.users.findById(tenantId, id);
    if (user.isNull || user.securityStamp != securityStamp || user.isLockedAt(nowStdTime()))
      throw new KymaUnauthorizedException("The session has ended, log in again").withCode("SessionEnded");
    if (!directory.isActive(tenantId))
      throw new KymaForbiddenException("The tenant is suspended").withCode("TenantSuspended");
    return AccessSession(user, scopesOf(tenantId, user.roles));
  }

  AccessSession changePassword(TenantId tenantId, UserAccountId id, string current, string newPassword) {
    auto user = require(tenantId, id);
    auto now = nowStdTime();
    if (current.length > maxPasswordLength || !credentials.verify(current, user.passwordHash)) {
      user.recordFailure(now, policy.maxFailedLogins, policy.lockMinutes);
      repos.users.update(user);
      throw new KymaForbiddenException("The current password is wrong").withCode("WrongPassword");
    }
    validatePassword(newPassword, policy.minPasswordLength, id.value);
    if (newPassword == current)
      throw new KymaValidationException("The new password must differ from the current one").withCode("PasswordPolicy");
    user.passwordHash = credentials.hash(newPassword);
    user.securityStamp = credentials.randomSecret();
    user.mustChangePassword = false;
    user.failedLogins = 0;
    user.update(UserId(id.value));
    repos.users.update(user);
    return AccessSession(user, scopesOf(tenantId, user.roles));
  }

  AccessSession updateProfile(TenantId tenantId, UserAccountId id, ProfileSpec profile) {
    auto user = require(tenantId, id);
    assignMatching(user, profile);
    validateProfile(user);
    user.update(UserId(id.value));
    repos.users.update(user);
    return AccessSession(user, scopesOf(tenantId, user.roles));
  }

  protected UserAccount require(TenantId tenantId, UserAccountId id) {
    auto user = repos.users.findById(tenantId, id);
    if (user.isNull)
      throw new KymaNotFoundException("User '" ~ idText(id) ~ "' not found");
    return user;
  }

  protected static KymaException invalidCredentials() {
    return new KymaUnauthorizedException("Unknown user, wrong password or locked account")
      .withCode("InvalidCredentials");
  }
}
