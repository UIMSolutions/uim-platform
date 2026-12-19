/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.integration_suite.application.dtos.results;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long purgedMessages; /// message logs beyond the retention
  long expiredEvents; /// queued events beyond the queue retention (estimated by age of the last event)

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return logEntries + purgedMessages + expiredEvents;
  }
}

/// What an event publication did.
struct PublishResult {
  string topic;
  long subscriptions; /// matching active subscriptions
  long enqueued; /// events put into queues
  long deadLettered; /// events moved to dead message queues
  long discarded; /// events dropped (queue full, no dead message queue; queue suspended)
  string queues; /// ids of the queues that took the event, comma separated
}

struct SeedResult {
  long packages;
  long flows;
  long mappings;
  long apiProxies;
  long apiProducts;
  long queues;
  long subscriptions;
  long partners;
  long messages;
  long webhooks;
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
  a.add(HousekeepingResult(0, 1, 3));
  assert(a.logEntries == 1 && a.purgedMessages == 3 && a.expiredEvents == 3 && a.total == 7);
  assert(resultJson(a)["purgedMessages"].get!long == 3);
  assert(resultJson(SeedResult(1, 2, 3))["mappings"].get!long == 3);
  auto p = PublishResult("a/b", 1, 1, 0, 0, "q");
  assert(resultJson(p)["queues"].get!string == "q");
}
