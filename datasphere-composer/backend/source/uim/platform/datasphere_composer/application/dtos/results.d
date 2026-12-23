/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.datasphere_composer.application.dtos.results;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long runs; /// composition runs beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return logEntries + runs;
  }
}

struct SeedResult {
  long providers;
  long dataProducts;
  long rules;
  long records;
  long profiles;
}

struct IngestResult {
  long records;
}

/// Start a composition run. Empty members: a generated name, every enabled data product.
struct StartRunRequest {
  TenantId tenantId;
  Caller caller;
  string name;
  string description;
  string[] dataProductIds;
}

/// Ingest records of one data product: a JSON array of objects. A member
/// "externalId" of an object (or the attribute named by externalIdAttribute)
/// becomes the key of the record.
struct IngestRequest {
  TenantId tenantId;
  Caller caller;
  string dataProductId;
  string records;
  string externalIdAttribute;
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
  a.add(HousekeepingResult(4, 1));
  assert(a.logEntries == 5 && a.runs == 3 && a.total == 8);
  assert(resultJson(a)["runs"].get!long == 3 && resultJson(SeedResult(1, 2))["dataProducts"].get!long == 2);
}
