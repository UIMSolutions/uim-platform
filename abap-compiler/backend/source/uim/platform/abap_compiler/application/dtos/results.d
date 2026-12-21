/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.abap_compiler.application.dtos.results;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long jobs; /// compilation jobs beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return logEntries + jobs;
  }
}

struct SeedResult {
  long programs;
  long jobs;
}

/// A compilation: a program of the repository (programId) or ad-hoc source
/// (sourceCode, programType, programName). Source given together with a
/// program compiles that source in the program's context without saving it.
struct CompileRequest {
  TenantId tenantId;
  Caller caller;
  string programId;
  string sourceCode;
  string programType;
  string programName;
  bool checkOnly; /// syntax check without code generation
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
  assert(a.logEntries == 5 && a.jobs == 3 && a.total == 8);
  assert(resultJson(a)["jobs"].get!long == 3 && resultJson(SeedResult(1, 2))["jobs"].get!long == 2);
}
