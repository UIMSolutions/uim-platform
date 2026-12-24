/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Typed identifiers and identifier rules. The service keeps its own id
/// template (a non-empty string value) instead of the typed identifiers of
/// uim-framework, which are being reworked upstream.
module uim.platform.html_repository.domain.types.ids;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:


/// A typed, string valued identifier: "" means "not set".
mixin template IdTemplate(T) {
  string value;

  this(string value) pure nothrow @nogc {
    this.value = value;
  }

  bool isNull() const pure nothrow @nogc {
    return value.length == 0;
  }

  string toString() const pure nothrow @nogc {
    return value;
  }
}

/// The tenant (zone, subaccount) every record belongs to.
struct TenantId { mixin IdTemplate!TenantId; }
/// A user (the user name of the built-in login, the user id of XSUAA).
struct UserId { mixin IdTemplate!UserId; }

/// An app host (service instance of plan app-host or app-runtime).
struct AppHostId { mixin IdTemplate!AppHostId; }
/// An HTML5 application.
struct HtmlAppId { mixin IdTemplate!HtmlAppId; }
struct AppVersionId { mixin IdTemplate!AppVersionId; }
/// A static file of a version (metadata; the bytes are kept by the file content store under the same key).
struct AppFileId { mixin IdTemplate!AppFileId; }
struct AppRouteId { mixin IdTemplate!AppRouteId; }
struct DeploymentId { mixin IdTemplate!DeploymentId; }
/// The registry entry of a tenant (its value is the tenant id).
struct TenantEntryId { mixin IdTemplate!TenantEntryId; }
struct RoleId { mixin IdTemplate!RoleId; }
struct UserAccountId { mixin IdTemplate!UserAccountId; }
struct LogEntryId { mixin IdTemplate!LogEntryId; }

enum size_t maxIdLength = 64;

/// A new identifier for server generated resources: 16 lowercase hex
/// characters (short enough for URLs, logs and keys).
string newResourceId() @trusted {
  import std.uuid : randomUUID;

  return randomUUID().toString.replace("-", "")[0 .. 16];
}

/// [A-Za-z0-9] followed by up to 63 of [A-Za-z0-9._-].
bool isValidId(string id) pure {
  if (id.length == 0 || id.length > maxIdLength)
    return false;
  foreach (i, c; id) {
    auto alnum = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
    if (i == 0 && !alnum)
      return false;
    if (!alnum && c != '.' && c != '_' && c != '-')
      return false;
  }
  return true;
}

void requireId(string id, string field) {
  if (!isValidId(id))
    throw HtmlRepositoryException.invalid("error.invalidId", "@field." ~ field, id);
}

/// A requested id, or a generated one.
string idOrNew(string requested, string field = "id") {
  auto id = requested.strip;
  if (id.length == 0)
    return newResourceId();
  requireId(id, field);
  return id;
}

///
unittest {
  auto a = newResourceId();
  assert(a.length == 16 && a != newResourceId());
  assert(AppHostId("a").value == "a" && HtmlAppId.init.isNull);
  assert(TenantId("t") == TenantId("t") && TenantId("t") != TenantId("u"));
  bool[TenantId] set;
  set[TenantId("t")] = true;
  assert(TenantId("t") in set);
  assert(isValidId("orders-ui") && isValidId("v1.2_a") && !isValidId("-a") && !isValidId("a b") && !isValidId(""));
  assert(idOrNew("").length == 16 && idOrNew("my-id") == "my-id");
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { idOrNew("a/b"); }));
}
