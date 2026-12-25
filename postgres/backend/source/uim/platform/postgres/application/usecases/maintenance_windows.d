/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain the weekly maintenance windows and record the maintenance.
module uim.platform.postgres.application.usecases.maintenance_windows;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManageMaintenanceWindowsUseCase : LifecycleInteractor!(MaintenanceWindow, MaintenanceWindowId, MaintenanceWindowInput), IManageMaintenanceWindows {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(MaintenanceWindow, MaintenanceWindowId) store() {
    return repos.maintenanceWindows;
  }

  protected override string term() {
    return "maintenanceWindow";
  }

  protected override void entering(TenantId t, ref MaintenanceWindow e, MaintenanceStatus to) {
    final switch (to) {
    case MaintenanceStatus.inProgress:
      activeInstanceOf(t, e.instanceId.value);
      return;
    case MaintenanceStatus.cancelled:
      e.nextMaintenanceAt = 0;
      return;
    case MaintenanceStatus.completed:
      e.lastMaintenanceAt = now;
      break;
    case MaintenanceStatus.scheduled:
      break;
    }
    e.nextMaintenanceAt = nextWeekly(now, e.dayOfWeek, e.startHourUtc);
  }

  protected override void beforeSave(TenantId t, ref MaintenanceWindow e, bool creating, const string[] changed,
    const Caller caller) {
    requireSingle(t, e);
    auto moved = changed.canFind("dayOfWeek") || changed.canFind("startHourUtc");
    if (creating || (moved && e.status != MaintenanceStatus.cancelled))
      e.nextMaintenanceAt = nextWeekly(now, e.dayOfWeek, e.startHourUtc);
  }

  MaintenanceWindow start(TenantId t, MaintenanceWindowId id, const Caller caller) {
    return switchTo(t, id, MaintenanceStatus.inProgress, "started", operateScope, caller);
  }

  MaintenanceWindow complete(TenantId t, MaintenanceWindowId id, const Caller caller) {
    return switchTo(t, id, MaintenanceStatus.completed, "completed", operateScope, caller);
  }
}
