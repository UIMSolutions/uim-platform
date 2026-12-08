/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Typed identifiers and identifier rules. TenantId and UserId come from
/// uim-framework (uim.service).
module uim.platform.redis.domain.types.ids;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

struct ServicePlanId { mixin IdTemplate!ServicePlanId; }
struct ServiceInstanceId { mixin IdTemplate!ServiceInstanceId; }
struct ServiceBindingId { mixin IdTemplate!ServiceBindingId; }
struct AccessRuleId { mixin IdTemplate!AccessRuleId; }
struct BackupId { mixin IdTemplate!BackupId; }
struct CacheEntryId { mixin IdTemplate!CacheEntryId; }
struct RoleId { mixin IdTemplate!RoleId; }
struct UserAccountId { mixin IdTemplate!UserAccountId; }
struct LogEntryId { mixin IdTemplate!LogEntryId; }

enum size_t maxIdLength = 64;

/// A new identifier for server generated resources: 16 lowercase hex
/// characters (short enough for URLs, logs and keys).
string newResourceId() @trusted {
  import std.uuid : randomUUID;
  import std.array : replace;

  return randomUUID().toString.replace("-", "")[0 .. 16];
}

/// [A-Za-z0-9] followed by up to 63 of [A-Za-z0-9._-] (technical names
/// such as "standard-1g", "cache-eu10" or "app.binding_1" qualify).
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
    throw RdsException.invalid("error.invalidId", "@field." ~ field, id);
}

/// A requested id, or a generated one.
string idOrNew(string requested, string field = "id") {
  auto id = requested.strip;
  if (id.length == 0)
    return newResourceId();
  requireId(id, field);
  return id;
}

/// An optional reference: "" or a valid id.
void requireOptionalId(string id, string field) {
  if (id.length)
    requireId(id, field);
}

///
unittest {
  auto a = newResourceId();
  assert(a.length == 16 && a != newResourceId());
  assert(ServicePlanId("p").value == "p" && BackupId.init.isNull);
  assert(isValidId("cache-eu10") && isValidId("v1.2_a") && !isValidId("-a") && !isValidId("a b") && !isValidId(""));
  assert(idOrNew("").length == 16 && idOrNew("my-id") == "my-id");
  assert(failsWith(RdsErrorKind.invalid, () { idOrNew("a/b"); }));
  requireOptionalId("", "planId");
}
