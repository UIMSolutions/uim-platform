/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.analytics.application.dtos.results;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long checkedConnections; /// connections whose check was due
  long failedConnections; /// of them: with a problem
  long logEntries; /// audit log entries beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return checkedConnections + logEntries;
  }
}

struct SeedResult {
  long connections;
  long assets;
  long published;
}

/// The outcome of checking a connection.
struct ConnectionCheckResult {
  string connectionId;
  bool ok;
  string status; /// the status afterwards
  string message; /// the problem in the caller's language ("" if ok)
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
  auto a = HousekeepingResult(1, 0, 2);
  a.add(HousekeepingResult(4, 1));
  assert(a.checkedConnections == 5 && a.failedConnections == 1 && a.total == 7);
  assert(resultJson(a)["logEntries"].get!long == 2);
  assert(resultJson(ConnectionCheckResult("c", true, "active"))["connectionId"].get!string == "c");
}
