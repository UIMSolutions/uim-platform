/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Generic driving port of a maintained resource (create, update, read,
/// list, delete). Reads and deletes take the caller: what is visible and
/// changeable can depend on the owner (notebooks, jobs, job runs, tables, experiments, models).
module uim.platform.responsibility.ports.usecases.resources;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

interface IManageResource(TEntity, TId, TInput) {
  TEntity create(CreateCommand!TInput c);
  TEntity update(UpdateCommand!TInput c);
  /// The entity, or notFound (also if it is not visible to the caller).
  TEntity get(TenantId t, TId id, const Caller caller);
  /// The entities visible to the caller.
  TEntity[] list(TenantId t, const Caller caller);
  void remove(TenantId t, TId id, const Caller caller);
}
