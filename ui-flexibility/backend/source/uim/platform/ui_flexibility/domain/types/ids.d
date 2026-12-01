/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Typed identifiers and identifier rules. TenantId and UserId come from
/// uim-framework (uim.service).
module uim.platform.ui_flexibility.domain.types.ids;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct FlexApplicationId { mixin IdTemplate!FlexApplicationId; }
struct FlexChangeId { mixin IdTemplate!FlexChangeId; }
struct FlexVariantId { mixin IdTemplate!FlexVariantId; }
struct FlexVersionId { mixin IdTemplate!FlexVersionId; }
struct FlexPersonalizationId { mixin IdTemplate!FlexPersonalizationId; }
struct RoleId { mixin IdTemplate!RoleId; }
struct UserAccountId { mixin IdTemplate!UserAccountId; }
struct LogEntryId { mixin IdTemplate!LogEntryId; }

enum size_t maxIdLength = 64;
/// SAPUI5 control ids may be long ("app--page--table-header-col1").
enum size_t maxSelectorLength = 512;

/// A new identifier for server generated resources: 16 lowercase hex
/// characters (short enough for URLs, logs and keys).
string newResourceId() @trusted {
  import std.uuid : randomUUID;
  import std.array : replace;

  return randomUUID().toString.replace("-", "")[0 .. 16];
}

/// [A-Za-z0-9] followed by up to 63 of [A-Za-z0-9._-] (technical names
/// such as "default", "sales.order.manage" or "v2-hide" qualify).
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

/// A SAPUI5 control id / selector: 1..512 characters of [A-Za-z0-9._:-]
/// ("--" separates view and control ids).
bool isValidSelector(string selector) pure {
  if (selector.length == 0 || selector.length > maxSelectorLength)
    return false;
  foreach (c; selector) {
    auto ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '_'
      || c == '-' || c == ':';
    if (!ok)
      return false;
  }
  return true;
}

/// A SAPUI5 namespace ("my.company.sales"): dot separated identifiers.
bool isValidNamespace(string ns) pure {
  if (ns.length == 0 || ns.length > 256 || ns[0] == '.' || ns[$ - 1] == '.')
    return false;
  bool start = true;
  foreach (c; ns) {
    if (c == '.') {
      if (start)
        return false;
      start = true;
      continue;
    }
    auto letter = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
    auto digit = c >= '0' && c <= '9';
    if (start && !letter)
      return false;
    if (!letter && !digit)
      return false;
    start = false;
  }
  return true;
}

void requireId(string id, string field) {
  if (!isValidId(id))
    throw FlxException.invalid("error.invalidId", "@field." ~ field, id);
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
  assert(FlexChangeId("c").value == "c" && FlexVariantId.init.isNull);
  assert(isValidId("sales.order.manage") && isValidId("v1.2_a") && !isValidId("-a") && !isValidId("a b") && !isValidId(""));
  assert(isValidSelector("app--page--table") && isValidSelector("sap.m.Button:1") && !isValidSelector("a b"));
  assert(isValidNamespace("my.company.sales") && !isValidNamespace("my..sales") && !isValidNamespace("1abc"));
  assert(idOrNew("").length == 16 && idOrNew("my-id") == "my-id");
  assert(failsWith(FlxErrorKind.invalid, () { idOrNew("a/b"); }));
}
