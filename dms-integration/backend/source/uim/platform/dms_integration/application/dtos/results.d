/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.dms_integration.application.dtos.results;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long checkedRepositories; /// connected repositories whose check was due
  long failedRepositories; /// of them: with a problem
  long expiredDocuments; /// active documents past validTo, now obsolete
  long expiredPermissions; /// permissions past validTo, removed
  long logEntries; /// audit log entries beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return checkedRepositories + expiredDocuments + expiredPermissions + logEntries;
  }
}

struct SeedResult {
  long repositories;
  long folders;
  long documents;
  long versions;
  long permissions;
}

/// The outcome of checking a repository.
struct RepositoryCheckResult {
  string repositoryId;
  bool ok;
  string status; /// the status afterwards
  string message; /// the problem in the caller's language ("" if ok)
}

/// The content of a document or version (download).
struct ContentResult {
  string fileName;
  string mimeType;
  immutable(ubyte)[] content;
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
  auto a = HousekeepingResult(1, 0, 0, 0, 2);
  a.add(HousekeepingResult(4, 1, 1));
  assert(a.checkedRepositories == 5 && a.failedRepositories == 1 && a.expiredDocuments == 1 && a.total == 8);
  assert(resultJson(a)["logEntries"].get!long == 2);
  assert(resultJson(RepositoryCheckResult("r", true, "active"))["repositoryId"].get!string == "r");
}
