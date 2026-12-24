/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge, demo and deployment operations;
/// requests of the actions and of the content delivery.
module uim.platform.html_repository.application.dtos.results;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

/// What one housekeeping run did (all counts).
struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long versions; /// archived versions beyond the retention
  long files; /// files of those versions
  long deployments; /// deployment records beyond the retention

  /// Add the counts of another run.
  void add(const HousekeepingResult other) @trusted {
    import std.traits : FieldNameTuple;

    static foreach (name; FieldNameTuple!HousekeepingResult)
      __traits(getMember, this, name) += __traits(getMember, other, name);
  }

  long total() const {
    return logEntries + versions + files + deployments;
  }
}

struct SeedResult {
  long hosts;
  long apps;
  long versions;
  long files;
  long routes;
  long deployments;
}

/// Activate a version of an application.
struct DeployRequest {
  TenantId tenantId;
  Caller caller;
  string appId;
  string versionId;
  string message;
}

/// What an archive upload did.
struct ArchiveResult {
  long files; /// files stored
  long replaced; /// of them replaced an existing file
  long bytes;
  string strippedRoot; /// the common top folder that was removed ("" if none)
}

/// Which route, application, version and file answer a request path.
struct RouteResolution {
  string path;
  bool found; /// a file answers the path
  string routeId;
  string routeName;
  string appId;
  string appName;
  string versionId;
  string versionCode;
  string filePath;
  string fileId;
  string authenticationType;
  string reason; /// why nothing answers ("" if found): a message key
}

/// A request for static content.
struct ContentRequest {
  TenantId tenantId;
  Caller caller;
  bool authenticated; /// the caller presented a valid token (or the service is open)
  string path; /// path inside the application (byApp) or the request path (byRoute)
  string ifNoneMatch; /// the If-None-Match header
}

/// The answer to a content request.
struct ContentResponse {
  int status = 200; /// 200 or 304
  string contentType;
  string etag;
  string cacheControl;
  immutable(ubyte)[] content;
  string appName;
  string versionCode;
  string path;
  bool fromCache;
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
  auto a = HousekeepingResult(1, 2, 3, 0);
  a.add(HousekeepingResult(4, 1, 0, 1));
  assert(a.logEntries == 5 && a.versions == 3 && a.total == 12);
  assert(resultJson(a)["versions"].get!long == 3 && resultJson(SeedResult(1, 2))["apps"].get!long == 2);
}
