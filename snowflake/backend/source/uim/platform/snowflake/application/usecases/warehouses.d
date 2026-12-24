/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain, start and suspend virtual warehouses.
module uim.platform.snowflake.application.usecases.warehouses;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class ManageWarehousesUseCase : LifecycleInteractor!(SnowflakeWarehouse, SnowflakeWarehouseId, WarehouseInput), IManageWarehouses {
  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override ISnowflakeRepository!(SnowflakeWarehouse, SnowflakeWarehouseId) store() {
    return repos.warehouses;
  }

  protected override string term() {
    return "warehouse";
  }

  protected override void entering(TenantId t, ref SnowflakeWarehouse e, WarehouseStatus to) {
    if (to == WarehouseStatus.started || to == WarehouseStatus.starting)
      activeAccountOf(t, e.accountId.value);
  }

  protected override void beforeSave(TenantId t, ref SnowflakeWarehouse e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.warehouses.findByReference(t, "accountId", e.accountId.value), e, "warehouse");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.warehouses, repos.warehouses.countAll(t)))
        throw SnowflakeException.ruleViolation("rule.quotaWarehouses", t.value, q.warehouses.to!string);
    }
  }

  SnowflakeWarehouse start(TenantId t, SnowflakeWarehouseId id, const Caller caller) {
    return switchTo(t, id, WarehouseStatus.started, "started", operateScope, caller);
  }

  SnowflakeWarehouse suspend(TenantId t, SnowflakeWarehouseId id, const Caller caller) {
    return switchTo(t, id, WarehouseStatus.suspended, "suspended", operateScope, caller);
  }
}
