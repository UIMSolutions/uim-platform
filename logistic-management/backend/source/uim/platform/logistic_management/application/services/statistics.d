/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.logistic_management.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

/// The numeric members of LgmStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!LgmStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class LgmStatisticsService : ILgmStatisticsService {
  protected LgmRepositories repos;
  protected IClock clock;

  this(LgmRepositories repos, IClock clock) {
    this.repos = repos;
    this.clock = clock;
  }

  LgmStatistics compute(TenantId t) {
    LgmStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (c; repos.carriers.findAll(t)) {
      s.carriers++;
      if (c.isActive)
        s.activeCarriers++;
    }
    foreach (l; repos.locations.findAll(t)) {
      s.locations++;
      if (l.isActive && l.isWarehouse)
        s.warehouses++;
    }
    foreach (f; repos.freightOrders.findAll(t)) {
      s.freightOrders++;
      if (f.status == FreightOrderStatus.draft || f.status == FreightOrderStatus.planned)
        s.openFreightOrders++;
      if (f.status == FreightOrderStatus.inTransit)
        s.freightOrdersInTransit++;
    }
    foreach (x; repos.shipments.findAll(t)) {
      s.shipments++;
      if (x.isChangeable)
        s.openShipments++;
    }
    foreach (d; repos.deliveries.findAll(t)) {
      s.deliveries++;
      if (d.isOpen)
        s.openDeliveries++;
      if (d.isOverdueAt(now))
        s.overdueDeliveries++;
    }
    foreach (o; repos.warehouseOrders.findAll(t)) {
      s.warehouseOrders++;
      if (o.isOpen)
        s.openWarehouseOrders++;
    }
    foreach (task; repos.warehouseTasks.findAll(t)) {
      if (task.isOpen)
        s.openWarehouseTasks++;
      if (task.status == WarehouseTaskStatus.confirmed && task.confirmedAt >= since)
        s.confirmedTasksLast24h++;
    }
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 21 && statisticNames[0] == "carriers");
}
