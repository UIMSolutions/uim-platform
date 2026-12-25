/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Base of the maintained resources: existence and id checks, stamps and
/// hooks for the rules of each entity.
module uim.platform.agentry.application.usecases.manage.resource;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

abstract class ResourceUseCase(E) : IManageResource!E {
  alias TId = typeof(E.init.id);
  protected IEntityRepository!E repo;

  this(IEntityRepository!E repo) {
    this.repo = repo;
  }

  /// Name used in messages, e.g. "Data table".
  protected abstract string label();

  /// Check and complete an entity before it is stored. previous.isNull on create.
  protected abstract void prepare(ref E next, const E previous, UserId by, ref string[] errors);

  /// Throws if the entity may not be removed.
  protected void beforeRemove(const E entity, UserId by) {
  }

  protected void afterSave(const E entity, bool created, UserId by) {
  }

  /// Throws AccessDeniedException if the tenant has no access.
  protected void authorize(TenantId tenantId) {
  }

  E[] list(TenantId tenantId) {
    authorize(tenantId);
    return repo.findByTenant(tenantId).sort!((a, b) => a.createdAt < b.createdAt).array;
  }

  E get(TenantId tenantId, string id) {
    authorize(tenantId);
    return id.length ? repo.findById(tenantId, TId(id)) : E.init;
  }

  UsecaseResult create(E draft, UserId by) {
    return guarded(() {
      authorize(draft.tenantId);
      auto fresh = newEntity!E(draft.tenantId, draft.id, by);
      draft.id = fresh.id;
      draft.createdAt = fresh.createdAt;
      draft.updatedAt = fresh.updatedAt;
      draft.createdBy = by;
      draft.updatedBy = by;
      string[] errors;
      prepare(draft, E.init, by, errors);
      if (errors.length)
        return invalid(errors);
      if (repo.existsById(draft.tenantId, draft.id))
        return conflict(label ~ " '" ~ draft.id.value ~ "' already exists");
      repo.save(draft);
      afterSave(draft, true, by);
      return created(draft.id.value, label ~ " created");
    });
  }

  UsecaseResult update(E changed, UserId by) {
    return guarded(() {
      authorize(changed.tenantId);
      auto previous = repo.findById(changed.tenantId, changed.id);
      if (previous.isNull)
        return notFound(label, changed.id.idText);
      string[] errors;
      prepare(changed, previous, by, errors);
      if (errors.length)
        return invalid(errors);
      touch(changed, by);
      repo.update(changed);
      afterSave(changed, false, by);
      return succeeded(changed.id.value, label ~ " updated");
    });
  }

  UsecaseResult remove(TenantId tenantId, string id, UserId by) {
    return guarded(() {
      auto entity = get(tenantId, id);
      if (entity.isNull)
        return notFound(label, id);
      beforeRemove(entity, by);
      repo.remove(entity);
      return succeeded(id, label ~ " deleted");
    });
  }
}

/// Report a duplicate (HTTP 422 through the business rule exception).
void ensureUnique(bool duplicate, string message) {
  if (duplicate)
    throw new BusinessRuleException(message);
}
