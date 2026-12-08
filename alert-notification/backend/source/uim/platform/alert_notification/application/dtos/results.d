/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge, flush and demo operations, and the
/// binding credentials.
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
  long completedOperations; /// provisioning / updating / deleting finished
  long backupsTaken; /// requested and scheduled backups completed
  long expiredBackups; /// completed backups beyond their retention
  long expiredKeys; /// cache entries past their TTL
  long removedInstances; /// instances deleted longer than the retention ago (with their data)
  long removedBindings; /// bindings revoked longer than the retention ago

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
  long plans;
  long instances;
  long bindings;
  long accessRules;
  long backups;
  long cacheEntries;
}

struct FlushResult {
  long entries;
}

/// Connection data of a binding (returned by the credentials and rotate
/// operations only).
struct BindingCredentials {
  string bindingId;
  string instanceId;
  string host;
  long port;
  string username;
  string password;
  bool tls;
  string uri;
}

/// A result as JSON: every member under its name (audit data, OData results).
Json resultJson(R)(const R r) @trusted {
  import std.traits : FieldNameTuple;

  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!R)
    j[name] = __traits(getMember, r, name);
  return j;
}

///
unittest {
  auto a = HousekeepingResult(1, 2);
  a.add(HousekeepingResult(0, 1, 3));
  assert(a.logEntries == 1 && a.completedOperations == 3 && a.backupsTaken == 3 && a.total == 7);
  assert(resultJson(a)["backupsTaken"].get!long == 3);
}
