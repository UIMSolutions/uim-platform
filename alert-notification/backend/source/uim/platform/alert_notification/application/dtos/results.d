/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations, and the routing
/// preview of an event.
module uim.platform.alert_notification.application.dtos.results;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long retriedDeliveries; /// due deliveries attempted again
  long recoveredDeliveries; /// of them delivered
  long failedDeliveries; /// of them failed for good
  long fallbackDeliveries; /// deliveries to fallback actions
  long endedSnoozes; /// subscriptions whose pause ended
  long expiredEvents; /// events beyond the event retention (with their deliveries)

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const @trusted {
    import std.traits : FieldNameTuple;

    long n;
    static foreach (name; FieldNameTuple!HousekeepingResult)
      n += __traits(getMember, this, name);
    return n;
  }
}

struct SeedResult {
  long conditions;
  long actions;
  long subscriptions;
  long events;
  long deliveries;
}

/// Where an event would go (PreviewRouting).
struct RoutingPreview {
  string[] subscriptionIds;
  string[] actionIds;
  string subscriptionsText; /// names
  string actionsText; /// names
}

/// A result as JSON: every member under its name (audit data, OData results).
Json resultJson(R)(const R r) @trusted {
  import std.traits : FieldNameTuple;

  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!R) {{
    static if (is(typeof(__traits(getMember, r, name)) : const(string[]))) {
      auto a = Json.emptyArray;
      foreach (v; __traits(getMember, r, name))
        a ~= Json(v);
      j[name] = a;
    } else
      j[name] = __traits(getMember, r, name);
  }}
  return j;
}

///
unittest {
  auto a = HousekeepingResult(1, 2);
  a.add(HousekeepingResult(0, 1, 3));
  assert(a.logEntries == 1 && a.retriedDeliveries == 3 && a.recoveredDeliveries == 3 && a.total == 7);
  assert(resultJson(a)["recoveredDeliveries"].get!long == 3);
  assert(resultJson(RoutingPreview(["s1"], ["a1", "a2"]))["actionIds"].length == 2);
}
