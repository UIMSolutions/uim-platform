/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// SQL warehouses (Manage; starting and stopping: Operate). A running SQL
/// warehouse or one still used by SQL jobs cannot be deleted.
module uim.platform.databricks.application.usecases.warehouses;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageWarehousesUseCase : WorkspaceResourceInteractor!(SqlWarehouse, SqlWarehouseId, WarehouseInput),
IManageWarehouses {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(SqlWarehouse, SqlWarehouseId) store() {
    return repos.warehouses;
  }

  protected override string term() {
    return "warehouse";
  }

  protected override string eventPrefix() {
    return "warehouse";
  }

  protected override WarehouseInput toInput(const SqlWarehouse e) {
    return WarehouseInput(e.workspaceId.value, e.name, e.description, cast(string) e.warehouseType, cast(string) e.size,
      e.minClusters, e.maxClusters, e.autoStopMinutes, e.photonEnabled, e.tags.dup);
  }

  protected override void fromInput(TenantId t, ref SqlWarehouse e, WarehouseInput i, bool creating, const Caller caller) {
    e.workspaceId = workspaceOf(t, i.workspaceId).id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.warehouseType = parseDomainEnumOr!WarehouseType(i.warehouseType, WarehouseType.pro, "warehouseType");
    e.size = parseDomainEnumOr!WarehouseSize(i.size, WarehouseSize.small, "size");
    e.minClusters = i.minClusters;
    e.maxClusters = i.maxClusters;
    e.autoStopMinutes = i.autoStopMinutes;
    // serverless warehouses always run Photon
    e.photonEnabled = e.warehouseType == WarehouseType.serverless ? true : i.photonEnabled;
    e.tags = cleanList(i.tags);
  }

  protected override void authorizeWrite(TenantId t, const SqlWarehouse e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override Json beforeRemove(TenantId t, const SqlWarehouse e, const Caller caller) {
    if (e.isActive)
      throw DbxException.ruleViolation("rule.warehouseActive", e.id.value, cast(string) e.state);
    auto jobs = repos.jobs.countByReference(t, "warehouseId", e.id.value);
    if (jobs > 0)
      throw DbxException.ruleViolation("rule.warehouseInUse", e.id.value, jobs.to!string);
    return Json.emptyObject;
  }

  SqlWarehouse start(TenantId t, SqlWarehouseId id, const Caller caller) {
    caller.require(operateScope);
    auto w = get(t, id, caller);
    requireRunning(workspaceOf(t, w.workspaceId.value));
    startWarehouse(w, now);
    return saved(t, w, "warehouse.started", caller);
  }

  SqlWarehouse stop(TenantId t, SqlWarehouseId id, const Caller caller) {
    caller.require(operateScope);
    auto w = get(t, id, caller);
    stopWarehouse(w, now);
    return saved(t, w, "warehouse.stopped", caller);
  }

  protected SqlWarehouse saved(TenantId t, SqlWarehouse w, string event, const Caller caller) {
    stampUpdated(w, caller.user, now);
    repos.warehouses.save(w);
    emit(event, t, caller.user, w.id.value, Json(["state": Json(cast(string) w.state)]));
    return w;
  }
}
