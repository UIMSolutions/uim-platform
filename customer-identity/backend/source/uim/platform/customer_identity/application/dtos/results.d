/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge, catalog and demo operations.
module uim.platform.customer_identity.application.dtos.results;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long timedOutExecutions; /// running or waiting executions beyond their deadline
  long scheduledRuns; /// executions of due schedules
  long purgedExecutions; /// finished executions beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return logEntries + timedOutExecutions + scheduledRuns + purgedExecutions;
  }
}

struct SeedResult {
  long catalogs;
  long commands;
  long inputSets;
  long executions;
  long schedules;
  long triggers;
  long accounts;
}

/// A result as JSON: every member under its name (audit data, OData results).
Json resultJson(R)(const R r) @trusted {
  import std.traits : FieldNameTuple;

  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!R) {{
    static if (is(typeof(__traits(getMember, r, name)) == enum))
      j[apiName(name)] = cast(string) __traits(getMember, r, name);
    else static if (is(typeof(__traits(getMember, r, name)) : const(string[]))) {
      auto a = Json.emptyArray;
      foreach (v; __traits(getMember, r, name))
        a ~= Json(v);
      j[apiName(name)] = a;
    } else
      j[apiName(name)] = __traits(getMember, r, name);
  }}
  return j;
}

///
unittest {
  auto a = HousekeepingResult(1, 2);
  a.add(HousekeepingResult(0, 1, 3, 4));
  assert(a.logEntries == 1 && a.timedOutExecutions == 3 && a.scheduledRuns == 3 && a.purgedExecutions == 4 && a.total == 11);
  assert(resultJson(a)["purgedExecutions"].get!long == 4);
  assert(resultJson(SeedResult(1, 2, 3))["inputSets"].get!long == 3);
}
