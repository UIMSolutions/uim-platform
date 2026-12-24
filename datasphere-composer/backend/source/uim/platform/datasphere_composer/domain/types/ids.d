/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Typed identifiers and identifier rules. The service keeps its own id
/// template (a non-empty string value) instead of the typed identifiers of
/// uim-framework, which are being reworked upstream.
module uim.platform.datasphere_composer.domain.types.ids;

import uim.platform.datasphere_composer;
import uim.foundation.core.datatypes.identifiers.typed : StringId;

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

struct DataProviderId { mixin IdTemplate!DataProviderId; }
struct DataProductId { mixin IdTemplate!DataProductId; }
struct UnificationRuleId { mixin IdTemplate!UnificationRuleId; }
struct DataSourceConfigId { mixin IdTemplate!DataSourceConfigId; }
struct AttributeMappingId { mixin IdTemplate!AttributeMappingId; }
struct SourceRecordId { mixin IdTemplate!SourceRecordId; }
struct CustomerProfileId { mixin IdTemplate!CustomerProfileId; }
struct CompositionRunId { mixin IdTemplate!CompositionRunId; }
/// The registry entry of a tenant (its value is the tenant id).
struct TenantEntryId { mixin IdTemplate!TenantEntryId; }
struct RoleId { mixin IdTemplate!RoleId; }
struct UserAccountId { mixin IdTemplate!UserAccountId; }
struct LogEntryId { mixin IdTemplate!LogEntryId; }
/// A file of the file storage.
struct StoredFileId { mixin IdTemplate!StoredFileId; }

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
    throw ComposerException.invalid("error.invalidId", "@field." ~ field, id);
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
  assert(DataProductId("a").value == "a" && CompositionRunId.init.isNull);
  assert(TenantId("t") == TenantId("t") && TenantId("t") != TenantId("u"));
  bool[TenantId] set;
  set[TenantId("t")] = true;
  assert(TenantId("t") in set);
  assert(isValidId("field-service") && isValidId("v1.2_a") && !isValidId("-a") && !isValidId("a b") && !isValidId(""));
  assert(idOrNew("").length == 16 && idOrNew("my-id") == "my-id");
  assert(failsWith(ComposerErrorKind.invalid, () { idOrNew("a/b"); }));
}
