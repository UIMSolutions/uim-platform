/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.event_mesh.application.dtos.results;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long expired; /// messages whose time to live was over
  long redelivered; /// messages not acknowledged in time, back in their queue
  long deadLettered; /// messages that used up their redeliveries
  long messages; /// finished messages beyond the retention
  long logEntries; /// audit log entries beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return expired + redelivered + deadLettered + messages + logEntries;
  }
}

struct SeedResult {
  long brokers;
  long queues;
  long topics;
  long subscriptions;
  long messages; /// publications
}

struct PurgeQueueResult {
  string queueId;
  long messages;
}

/// What the upkeep of the messages did.
struct MessageUpkeep {
  long expired;
  long redelivered;
  long deadLettered;
}

/// A publication: to a topic (topicId or topicString, on a broker) or
/// directly to a queue (queueId).
struct PublishRequest {
  TenantId tenantId;
  Caller caller;
  string brokerServiceId; /// optional with topicId or queueId
  string topicId;
  string topicString;
  string queueId;
  string publisherId; /// the publishing application
  string correlationId;
  string contentType = "application/json";
  string payload;
  string deliveryMode = "persistent";
  string priority = "normal";
  string replyTo;
  long timeToLive; /// seconds
}

struct PublishResult {
  string publicationId;
  long delivered; /// copies that wait for a consumer
  long rejected; /// copies a queue refused, or 1 if nobody wanted the message
  long brokers; /// brokers reached
  string messageIds; /// ids of the copies, separated by commas
}

struct ReceiveRequest {
  TenantId tenantId;
  Caller caller;
  string queueId;
  string subscriptionId;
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
  auto a = HousekeepingResult(1, 2, 0, 0, 1);
  a.add(HousekeepingResult(4, 1));
  assert(a.expired == 5 && a.redelivered == 3 && a.total == 9);
  assert(resultJson(a)["redelivered"].get!long == 3 && resultJson(PurgeQueueResult("q", 2))["queueId"].get!string == "q");
}
