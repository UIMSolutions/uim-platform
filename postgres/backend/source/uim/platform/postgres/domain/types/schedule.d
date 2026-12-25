/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Recurring times: the daily backup window ("04:00-05:00") and the weekly
/// maintenance (weekday and hour). All times are UTC.
module uim.platform.postgres.domain.types.schedule;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// Minutes after midnight of "HH:MM", or -1.
private int minutesOf(string text) pure {
  if (text.length != 5 || text[2] != ':')
    return -1;
  foreach (i; [0, 1, 3, 4])
    if (text[i] < '0' || text[i] > '9')
      return -1;
  auto hours = (text[0] - '0') * 10 + (text[1] - '0');
  auto minutes = (text[3] - '0') * 10 + (text[4] - '0');
  return hours < 24 && minutes < 60 ? hours * 60 + minutes : -1;
}

/// "" or "HH:MM-HH:MM" (it may pass midnight, but not be empty).
void requireTimeWindow(string window, string field) {
  if (window.length == 0)
    return;
  auto from = window.length == 11 ? minutesOf(window[0 .. 5]) : -1;
  auto to = window.length == 11 ? minutesOf(window[6 .. $]) : -1;
  if (from < 0 || to < 0 || from == to || window[5] != '-')
    throw PostgresException.invalid("error.timeWindow", "@field." ~ field, window);
}

private enum long hnsecsPerMinute = 60 * hnsecsPerSecondL;

/// The next start of a daily window after a time ("" starts at midnight).
long nextDaily(long after, string window) pure {
  auto start = window.length >= 5 ? max(0, minutesOf(window[0 .. 5])) : 0;
  auto next = after - after % hnsecsPerDayL + start * hnsecsPerMinute;
  return next > after ? next : next + hnsecsPerDayL;
}

/// The next weekday and hour after a time. Std time starts on a Monday (0001-01-01).
long nextWeekly(long after, Weekday day, int hour) pure {
  auto week = 7 * hnsecsPerDayL;
  auto index = domainEnumIndex(day);
  auto next = after - after % week + index * hnsecsPerDayL + hour * 60 * hnsecsPerMinute;
  return next > after ? next : next + week;
}

/// The position of an enumeration value.
int domainEnumIndex(E)(E value) pure if (is(E == enum)) {
  import std.traits : EnumMembers;

  int i;
  static foreach (m; EnumMembers!E) {
    if (value == m)
      return i;
    i++;
  }
  assert(false);
}

///
unittest {
  requireTimeWindow("04:00-05:00", "backupWindow");
  requireTimeWindow("23:30-00:30", "backupWindow");
  requireTimeWindow("", "backupWindow");
  foreach (bad; ["4-5", "24:00-25:00", "04:00-04:00", "04:00/05:00", "aa:bb-cc:dd"])
    assert(failsWith(PostgresErrorKind.invalid, () { requireTimeWindow(bad, "backupWindow"); }), bad);
  auto noon = parseIsoTime("2026-06-01T12:00:00Z"); // a Monday
  assert(isoTimeText(nextDaily(noon, "04:00-05:00")) == "2026-06-02T04:00:00Z");
  assert(isoTimeText(nextDaily(noon, "13:30-14:00")) == "2026-06-01T13:30:00Z");
  assert(isoTimeText(nextWeekly(noon, Weekday.sunday, 2)) == "2026-06-07T02:00:00Z");
  assert(isoTimeText(nextWeekly(noon, Weekday.monday, 12)) == "2026-06-08T12:00:00Z", "strictly later");
  assert(isoTimeText(nextWeekly(noon, Weekday.monday, 13)) == "2026-06-01T13:00:00Z");
}
