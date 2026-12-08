/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge, demo and evaluation operations.
module uim.platform.feature_flags.application.dtos.results;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long flushedFlags; /// flags whose evaluation counters were written
  long flushedEvaluations; /// evaluations written
  long expiredFlags; /// temporary flags past their expiry (reported, not changed)

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  /// The work done (expired flags are only reported).
  long total() const {
    return logEntries + flushedFlags + flushedEvaluations;
  }
}

struct SeedResult {
  long instances;
  long flags;
  long rules;
  long evaluations;
}

/// The answer of an evaluation (SDK API, evaluation console, CLI).
struct EvaluationResult {
  string flagId;
  string flagName;
  string instanceId;
  FlagType type_ = FlagType.boolean;
  string variation; /// "" for unknown flags
  EvaluationReason reason = EvaluationReason.notFound;
  string ruleId;
  string ruleName;
  string identifier;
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
  a.add(HousekeepingResult(0, 1, 30, 4));
  assert(a.logEntries == 1 && a.flushedFlags == 3 && a.flushedEvaluations == 30 && a.total == 34 && a.expiredFlags == 4);
  assert(resultJson(a)["flushedEvaluations"].get!long == 30);
  assert(resultJson(SeedResult(1, 2, 3, 4))["rules"].get!long == 3);
}
