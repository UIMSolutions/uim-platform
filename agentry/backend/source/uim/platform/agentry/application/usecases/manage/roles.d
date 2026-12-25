/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.usecases.manage.roles;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageRolesUseCase : ResourceUseCase!Role {
  protected IEntityRepository!UserAccount users;

  this(IEntityRepository!Role repo, IEntityRepository!UserAccount users) {
    super(repo);
    this.users = users;
  }

  protected override string label() {
    return "Role";
  }

  override UsecaseResult create(Role draft, UserId by) {
    if (draft.id.isNull || !isValidKey(draft.id.value))
      return invalid("the id may contain letters, digits and . _ @ - (at most 64 characters)");
    return super.create(draft, by);
  }

  protected override void prepare(ref Role next, const Role previous, UserId by, ref string[] errors) {
    if (previous.builtIn)
      throw new BusinessRuleException("Built-in roles cannot be changed");
    if (next.name.strip.length == 0)
      next.name = next.id.value;
    foreach (s; next.scopes)
      if (!knownScopes.canFind(s))
        errors ~= "scope '" ~ s ~ "' must be one of " ~ knownScopes.join(", ");
    if (next.scopes.length == 0)
      errors ~= "at least one scope is required";
    if (errors.length)
      return;
    // every scope needs Read, else its holder could not open the app
    next.scopes = knownScopes.filter!(s => s == readScope || next.scopes.canFind(s)).array;
    if (!previous.isNull && previous.scopes.canFind(adminScope) && !next.scopes.canFind(adminScope)) {
      auto others = repo.findByTenant(next.tenantId).filter!(r => r.id != next.id).array;
      if (!users.findByTenant(next.tenantId).any!(u => !u.locked && effectiveScopes(others, u.roles).canFind(adminScope)))
        throw new BusinessRuleException("The tenant needs at least one active administrator");
    }
  }

  protected override void beforeRemove(const Role entity, UserId by) {
    if (entity.builtIn)
      throw new BusinessRuleException("Built-in roles cannot be deleted");
    auto holders = users.findByTenant(entity.tenantId).count!(u => u.roles.canFind(entity.id.value));
    if (holders)
      throw new BusinessRuleException("The role is assigned to %d user(s)".format(holders));
  }
}
