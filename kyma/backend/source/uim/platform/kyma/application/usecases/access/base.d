/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Shared rules of the identity and access management.
module uim.platform.kyma.application.usecases.access.base;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Base of the access interactors.
abstract class AccessInteractor {
  protected KymaRepositories repos;
  protected IKymaEventPublisher publisher;
  protected ITenantDirectory directory;

  this(KymaRepositories repos, IKymaEventPublisher publisher, ITenantDirectory directory) {
    this.repos = repos;
    this.publisher = publisher;
    this.directory = directory;
  }

  protected string[] scopesOf(TenantId tenantId, const string[] roles) {
    return effectiveScopes(repos.roles.findByTenant(tenantId), roles, directory.isProvider(tenantId));
  }

  /// Some unlocked user must stay able to maintain users.
  protected void requireAdministrator(TenantId tenantId, const KymaRole[] roles, const UserAccount[] users) {
    auto provider = directory.isProvider(tenantId);
    if (!users.any!(u => !u.locked && effectiveScopes(roles, u.roles, provider).canFind(userAdminScope)))
      throw new KymaConflictException("At least one unlocked user must be able to maintain users")
        .withCode("LastAdministrator");
  }

  protected void publish(string topic, KymaCaller caller, string id, string name) {
    publisher.publish(topic, Json.emptyObject
        .set("tenantId", idText(caller.tenantId))
        .set("actor", idText(caller.userId))
        .set("id", id)
        .set("name", name));
  }
}
