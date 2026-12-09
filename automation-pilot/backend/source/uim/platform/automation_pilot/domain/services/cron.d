/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Cron expressions of recurring schedules (UTC, minute precision):
///
///   minute hour day-of-month month day-of-week
///   0-59   0-23 1-31         1-12  0-7 (0 and 7 = Sunday)
///
/// A field is "*", a value, a range "a-b", a step "*/n" or "a-b/n", or a
/// list of those ("0,30", "MON-FRI"). Months and weekdays also take
/// their English abbreviations (JAN-DEC, SUN-SAT). Shortcuts: @hourly,
/// @daily (@midnight), @weekly, @monthly, @yearly (@annually). If both day
/// fields are restricted, a day matches if either matches (as in cron).
module uim.platform.automation_pilot.domain.services.cron;

import std.datetime : Date, DateTime, TimeOfDay, days, minutes;
import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct CronSchedule {
  bool[60] minutes;
  bool[24] hours;
  bool[32] daysOfMonth; /// 1-31
  bool[13] months; /// 1-12
  bool[7] weekdays; /// 0 = Sunday
  bool anyDayOfMonth;
  bool anyWeekday;
  string text; /// the normalized expression
}

private enum string[] monthNames = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
private enum string[] weekdayNames = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

private int fieldValue(string token, int min, int max, const string[] names, int nameBase, string expression) {
  import std.uni : toUpper;

  auto t = token.strip;
  foreach (i, n; names)
    if (t.toUpper == n)
      return cast(int) i + nameBase;
  int v;
  try
    v = t.to!int;
  catch (Exception)
    throw AplException.invalid("error.invalidCron", expression);
  if (v < min || v > max)
    throw AplException.invalid("error.invalidCron", expression);
  return v;
}

/// Mark the values of one field.
private void parseField(bool[] target, string field, int min, int max, const string[] names, int nameBase,
  string expression) {
  if (field.length == 0)
    throw AplException.invalid("error.invalidCron", expression);
  foreach (item; field.split(",")) {
    auto step = 1;
    auto range = item;
    auto slash = item.indexOf('/');
    if (slash >= 0) {
      range = item[0 .. slash];
      step = fieldValue(item[slash + 1 .. $], 1, max, null, 0, expression);
    }
    int from, to;
    if (range == "*") {
      from = min;
      to = max;
    } else if (range.indexOf('-') > 0) {
      auto dash = range.indexOf('-');
      from = fieldValue(range[0 .. dash], min, max, names, nameBase, expression);
      to = fieldValue(range[dash + 1 .. $], min, max, names, nameBase, expression);
      if (from > to)
        throw AplException.invalid("error.invalidCron", expression);
    } else {
      from = fieldValue(range, min, max, names, nameBase, expression);
      to = slash >= 0 ? max : from; // "5/15" = from 5 every 15
    }
    for (auto v = from; v <= to; v += step)
      target[v] = true;
  }
}

/// Parse a cron expression; throws invalid.
CronSchedule parseCron(string expression) {
  auto e = expression.strip;
  switch (e.toLower) {
  case "@hourly":
    e = "0 * * * *";
    break;
  case "@daily":
  case "@midnight":
    e = "0 0 * * *";
    break;
  case "@weekly":
    e = "0 0 * * 0";
    break;
  case "@monthly":
    e = "0 0 1 * *";
    break;
  case "@yearly":
  case "@annually":
    e = "0 0 1 1 *";
    break;
  default:
    break;
  }
  auto fields = e.split!(c => c == ' ' || c == '\t').filter!(f => f.length > 0).array;
  if (fields.length != 5)
    throw AplException.invalid("error.invalidCron", expression);
  CronSchedule c;
  parseField(c.minutes[], fields[0], 0, 59, null, 0, expression);
  parseField(c.hours[], fields[1], 0, 23, null, 0, expression);
  parseField(c.daysOfMonth[], fields[2], 1, 31, null, 0, expression);
  parseField(c.months[], fields[3], 1, 12, monthNames, 1, expression);
  bool[8] weekdays;
  parseField(weekdays[], fields[4], 0, 7, weekdayNames, 0, expression);
  foreach (d; 0 .. 7)
    c.weekdays[d] = weekdays[d];
  if (weekdays[7])
    c.weekdays[0] = true;
  c.anyDayOfMonth = fields[2] == "*";
  c.anyWeekday = fields[4] == "*";
  c.text = fields.join(" ");
  return c;
}

/// Is the expression valid?
bool isValidCron(string expression) {
  try {
    parseCron(expression);
    return true;
  } catch (AutomationPilotException) {
    return false;
  }
}

private bool dayMatches(const CronSchedule c, Date day) {
  auto dom = c.daysOfMonth[day.day];
  auto dow = c.weekdays[cast(int) day.dayOfWeek];
  if (c.anyDayOfMonth && c.anyWeekday)
    return true;
  if (c.anyDayOfMonth)
    return dow;
  if (c.anyWeekday)
    return dom;
  return dom || dow;
}

/// The first point in time strictly after `after` (std time, UTC) that
/// matches, or 0 if there is none within five years ("0 0 31 2 *").
long nextCronTime(const CronSchedule c, long after) @trusted {
  auto t = SysTime(after, UTC());
  auto start = DateTime(t.year, t.month, t.day, t.hour, t.minute, 0) + 1.minutes;
  auto day = start.date;
  foreach (i; 0 .. 366 * 5) {
    if (c.months[day.month] && dayMatches(c, day)) {
      auto firstDay = i == 0;
      foreach (h; (firstDay ? start.hour : 0) .. 24) {
        if (!c.hours[h])
          continue;
        foreach (m; (firstDay && h == start.hour ? start.minute : 0) .. 60)
          if (c.minutes[m])
            return SysTime(DateTime(day, TimeOfDay(h, m, 0)), UTC()).stdTime;
      }
    }
    day += 1.days;
  }
  return 0;
}

/// Next run of an expression after a time (parses first).
long nextCronTime(string expression, long after) {
  return nextCronTime(parseCron(expression), after);
}

///
unittest {
  auto at = parseIsoTime("2026-03-10T10:17:30Z"); // a Tuesday
  assert(isoTimeText(nextCronTime("*/15 * * * *", at)) == "2026-03-10T10:30:00Z");
  assert(isoTimeText(nextCronTime("0 * * * *", at)) == "2026-03-10T11:00:00Z");
  assert(isoTimeText(nextCronTime("@daily", at)) == "2026-03-11T00:00:00Z");
  assert(isoTimeText(nextCronTime("30 6 * * MON-FRI", at)) == "2026-03-11T06:30:00Z");
  assert(isoTimeText(nextCronTime("0 9 * * sat,sun", at)) == "2026-03-14T09:00:00Z");
  assert(isoTimeText(nextCronTime("0 0 1 * *", at)) == "2026-04-01T00:00:00Z");
  assert(isoTimeText(nextCronTime("0 12 29 2 *", at)) == "2028-02-29T12:00:00Z", "leap day");
  assert(isoTimeText(nextCronTime("0 0 * * 7", at)) == "2026-03-15T00:00:00Z", "7 = Sunday");
  assert(isoTimeText(nextCronTime("0 8 15 * 1", at)) == "2026-03-15T08:00:00Z", "day of month or weekday");
  assert(isoTimeText(nextCronTime("17 10 * * *", at)) == "2026-03-11T10:17:00Z", "strictly after");
  assert(isoTimeText(nextCronTime("5/20 * * * *", at)) == "2026-03-10T10:25:00Z");
  assert(nextCronTime("0 0 31 2 *", at) == 0, "never");
  assert(parseCron("@hourly").text == "0 * * * *");
  foreach (bad; ["", "* * * *", "60 * * * *", "* 24 * * *", "* * 0 * *", "* * * 13 *", "5-1 * * * *", "*/0 * * * *", "x * * * *"])
    assert(!isValidCron(bad), bad);
  assert(isValidCron("0 0,12 1-15/2 JAN-JUN *"));
}
