/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge, import and demo operations.
module uim.platform.destination.application.dtos.results;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long expiredCertificates; /// certificates past their validity
  long expiringCertificates; /// certificates within certificateWarningDays
  long checkedDestinations; /// re-checked destinations (recheckHours)

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  /// Work done (certificate counts are findings, not work).
  long total() const {
    return logEntries + checkedDestinations;
  }
}

struct SeedResult {
  long certificates;
  long fragments;
  long destinations;
}

/// What an import did; errors: "<name>: <message>" per failed entry.
struct ImportResult {
  long created;
  long updated;
  long skipped;
  long failed;
  string[] errors;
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
  assert(a.logEntries == 1 && a.expiredCertificates == 3 && a.expiringCertificates == 3 && a.checkedDestinations == 4);
  assert(a.total == 5 && resultJson(a)["checkedDestinations"].get!long == 4);
  assert(resultJson(SeedResult(1, 2, 3))["destinations"].get!long == 3);
  auto i = resultJson(ImportResult(1, 0, 0, 1, ["x: invalid"]));
  assert(i["failed"].get!long == 1 && i["errors"][0].get!string == "x: invalid");
}
