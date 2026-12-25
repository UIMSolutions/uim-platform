/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations; requests of the actions.
module uim.platform.postgres.application.dtos.results;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long expiredBindings; /// bindings past their expiry
  long removedBindings; /// ended bindings beyond the retention
  long movedWindows; /// maintenance windows missed and moved to the next week

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return logEntries + expiredBindings + removedBindings + movedWindows;
  }
}

struct SeedResult {
  long instances;
  long bindings;
  long configurations;
  long backupPolicies;
  long databaseUsers;
  long extensions;
  long maintenanceWindows;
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
  auto a = HousekeepingResult(1, 2, 1);
  a.add(HousekeepingResult(4, 1, 0));
  assert(a.logEntries == 5 && a.expiredBindings == 3 && a.total == 9);
  assert(resultJson(a)["expiredBindings"].get!long == 3 && resultJson(SeedResult(1, 2))["bindings"].get!long == 2);
}
