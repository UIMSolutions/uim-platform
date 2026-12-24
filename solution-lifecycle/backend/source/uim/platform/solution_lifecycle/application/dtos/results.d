/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations; requests of the actions.
module uim.platform.solution_lifecycle.application.dtos.results;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long operations; /// ended operations beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return logEntries + operations;
  }
}

struct SeedResult {
  long archives;
  long solutions;
  long operations;
}

/// Deploy an archive as a solution of a space.
struct DeployRequest {
  TenantId tenantId;
  Caller caller;
  string archiveId;
  string solutionType; /// "" = standard
  string spaceId;
  string extensionDescriptor; /// JSON object, optional
}

/// Deploy another archive over a solution.
struct UpdateMtaRequest {
  TenantId tenantId;
  Caller caller;
  string id;
  string archiveId;
  string extensionDescriptor;
}

/// Subscribe to a solution another tenant provides.
struct SubscribeRequest {
  TenantId tenantId;
  Caller caller;
  string providerTenantId;
  string providerMtaId;
  string providerSpaceId; /// "" = any space
  string extensionDescriptor;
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
  assert(a.logEntries == 5 && a.operations == 3 && a.total == 8);
  assert(resultJson(a)["operations"].get!long == 3 && resultJson(SeedResult(1, 2))["solutions"].get!long == 2);
}
