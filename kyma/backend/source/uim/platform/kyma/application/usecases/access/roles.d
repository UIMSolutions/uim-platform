/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Interactor: roles. The delivered roles are fixed; own roles combine the known scopes.
module uim.platform.kyma.application.usecases.access.roles;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class ManageRolesUseCase : AccessInteractor, IManageRolesUseCase {
  this(KymaRepositories repos, IKymaEventPublisher publisher, ITenantDirectory directory) {
    super(repos, publisher, directory);
  }

  KymaRole[] list(KymaCaller caller) {
    caller.require(userAdminScope);
    return repos.roles.findByTenant(caller.tenantId).sort!((a, b) => a.id.value < b.id.value).array;
  }

  KymaRole get(KymaCaller caller, RoleId id) {
    caller.require(userAdminScope);
    auto role = repos.roles.findById(caller.tenantId, id);
    if (role.isNull)
      throw new KymaNotFoundException("Role '" ~ idText(id) ~ "' not found");
    return role;
  }

  KymaRole create(KymaCaller caller, string id, RoleSpec spec) {
    caller.require(userAdminScope);
    auto key = id.strip;
    validateAccessId("The role id", key);
    ensureState(repos.roles.findById(caller.tenantId, RoleId(key)).isNull, "Role '" ~ key ~ "' already exists");
    auto role = KymaRole(caller.tenantId, RoleId(key), caller.userId);
    apply(caller, role, spec);
    repos.roles.save(role);
    return role;
  }

  KymaRole update(KymaCaller caller, RoleId id, RoleSpec spec) {
    auto role = getOwn(caller, id);
    apply(caller, role, spec);
    auto roles = repos.roles.findByTenant(caller.tenantId).map!(r => r.id == id ? role : r).array;
    requireAdministrator(caller.tenantId, roles, repos.users.findByTenant(caller.tenantId));
    role.update(caller.userId);
    repos.roles.update(role);
    return role;
  }

  void remove(KymaCaller caller, RoleId id) {
    auto role = getOwn(caller, id);
    auto users = repos.users.countByTenant(caller.tenantId, (UserAccount u) => u.roles.canFind(id.value));
    ensureState(users == 0, "Role '" ~ id.value ~ "' is assigned to " ~ users.to!string ~ " user(s)");
    repos.roles.remove(role);
  }

  /// An editable role whose scopes the caller holds.
  protected KymaRole getOwn(KymaCaller caller, RoleId id) {
    auto role = get(caller, id);
    if (role.builtIn)
      throw new KymaConflictException("Delivered roles cannot be changed").withCode("BuiltInRole");
    requireCover(caller, role.scopes);
    return role;
  }

  protected static void requireCover(KymaCaller caller, const string[] scopes) {
    if (!caller.covers(scopes))
      throw new KymaForbiddenException("The role includes permissions you do not have").withCode("ExceedsPermissions");
  }

  protected static void apply(KymaCaller caller, ref KymaRole role, RoleSpec spec) {
    role.name = spec.name.strip.length > 0 ? spec.name.strip : role.id.value;
    role.description = spec.description.strip;
    foreach (s; spec.scopes)
      validate(knownScopes.canFind(s), "Unknown scope '" ~ s ~ "'");
    role.scopes = knownScopes.filter!(s => spec.scopes.canFind(s)).map!(s => cast(string) s).array;
    validate(role.scopes.length > 0, "A role needs at least one scope");
    // everything else builds on reading
    validate(role.scopes.canFind(viewerScope), "A role must include " ~ viewerScope);
    requireCover(caller, role.scopes);
  }
}
