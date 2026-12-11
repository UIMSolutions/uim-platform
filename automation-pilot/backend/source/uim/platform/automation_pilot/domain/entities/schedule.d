/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A schedule runs a command once at a time or recurring by a cron
/// expression (UTC), with stored input values and / or an input set. The
/// housekeeping worker starts the due schedules (trigger "schedule");
/// once schedules are completed after their run. Paused schedules do not
/// run; resuming computes the next run from now (missed runs are skipped).
module uim.platform.automation_pilot.domain.entities.schedule;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct Schedule {
  mixin TenantEntity!ScheduleId;

  string name;
  string description;
  string commandId;
  string inputSetId;
  string[] input; /// "key=value" (override the input set)
  ScheduleKind kind = ScheduleKind.recurring;
  string cron = "0 6 * * *";
  long runAt; /// once: std time
  ScheduleStatus status = ScheduleStatus.active;
  long nextRunAt;
  long lastRunAt;
  string lastExecutionId;
  string lastStatus;
  long runs;

  bool isActive() const {
    return status == ScheduleStatus.active;
  }

  bool isDueAt(long now) const {
    return isActive && nextRunAt > 0 && nextRunAt <= now;
  }

  /// The next run after `after` (0: none).
  long nextAfter(long after) const {
    final switch (kind) {
    case ScheduleKind.once:
      return runs == 0 && runAt > 0 ? runAt : 0;
    case ScheduleKind.recurring:
      return nextCronTime(cron, after);
    }
  }

  void validate() const {
    requireId(id.value, "scheduleId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireId(commandId, "commandId");
    requireOptionalId(inputSetId, "inputSetId");
    parseKeyValues(input, "input");
    final switch (kind) {
    case ScheduleKind.once:
      if (runAt <= 0)
        throw AplException.invalid("error.required", "@field.runAt");
      break;
    case ScheduleKind.recurring:
      parseCron(cron);
      break;
    }
  }
}

///
unittest {
  Schedule s;
  s.id = ScheduleId("nightly");
  s.name = "Nightly check";
  s.commandId = "health-check";
  s.cron = "0 2 * * *";
  s.validate();
  auto day = parseIsoTime("2026-12-10T00:00:00Z");
  s.nextRunAt = s.nextAfter(day);
  assert(isoTimeText(s.nextRunAt) == "2026-12-10T02:00:00Z" && !s.isDueAt(day) && s.isDueAt(s.nextRunAt));
  s.kind = ScheduleKind.once;
  assert(failsWith(AplErrorKind.invalid, () { s.validate(); }), "runAt");
  s.runAt = day;
  assert(s.nextAfter(0) == day);
  s.runs = 1;
  assert(s.nextAfter(0) == 0);
  s.kind = ScheduleKind.recurring;
  s.cron = "61 * * * *";
  assert(failsWith(AplErrorKind.invalid, () { s.validate(); }));
}
