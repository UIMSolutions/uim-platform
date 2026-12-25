/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The weekly maintenance of an instance (one window per instance).
module uim.platform.postgres.domain.entities.maintenance_window;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct MaintenanceWindow {
  mixin TenantEntity!MaintenanceWindowId;

  ServiceInstanceId instanceId;
  Weekday dayOfWeek = Weekday.sunday;
  int startHourUtc = 2; /// 0 … 23
  int durationHours = 1; /// 1 … 8
  bool autoMinorVersionUpgrade = true;
  MaintenanceStatus status = MaintenanceStatus.scheduled;
  long lastMaintenanceAt; /// (computed)
  long nextMaintenanceAt; /// 0 while cancelled (computed)

  /// Due within a day.
  bool isUpcoming(long now) const {
    return nextMaintenanceAt > now && nextMaintenanceAt <= plusDays(now, 1);
  }

  void validate() const {
    requireId(instanceId.value, "instanceId");
    requireRange(startHourUtc, 0, 23, "startHourUtc");
    requireRange(durationHours, 1, 8, "durationHours");
  }
}

///
unittest {
  MaintenanceWindow m;
  m.instanceId = ServiceInstanceId("orders");
  m.validate();
  m.nextMaintenanceAt = plusDays(0, 3);
  assert(m.isUpcoming(plusDays(0, 2)) && !m.isUpcoming(plusDays(0, 1)) && !m.isUpcoming(plusDays(0, 3)));
  m.durationHours = 9;
  assert(failsWith(PostgresErrorKind.invalid, () { m.validate(); }));
}
