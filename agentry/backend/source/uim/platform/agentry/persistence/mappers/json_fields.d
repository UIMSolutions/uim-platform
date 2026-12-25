/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Defensive accessors for record fields (missing or mistyped fields fall back to defaults).
module uim.platform.agentry.persistence.mappers.json_fields;

import std.datetime.systime : SysTime;
import std.datetime.timezone : UTC;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

string fieldString(Json record, string key, string defaultValue = "") {
  auto v = key in record;
  if (v is null || v.type != Json.Type.string)
    return defaultValue;
  return v.get!string;
}

long fieldLong(Json record, string key, long defaultValue = 0) {
  auto v = key in record;
  if (v is null)
    return defaultValue;
  if (v.type == Json.Type.int_)
    return v.get!long;
  if (v.type == Json.Type.float_)
    return cast(long) v.get!double;
  if (v.type == Json.Type.string) {
    try
      return v.get!string.to!long;
    catch (Exception)
      return defaultValue;
  }
  return defaultValue;
}

bool fieldBool(Json record, string key, bool defaultValue = false) {
  auto v = key in record;
  if (v is null || v.type != Json.Type.bool_)
    return defaultValue;
  return v.get!bool;
}

string[] fieldStrings(Json record, string key) {
  auto v = key in record;
  if (v is null || v.type != Json.Type.array)
    return null;
  string[] result;
  foreach (item; v.get!(Json[]))
    if (item.type == Json.Type.string)
      result ~= item.get!string;
  return result;
}

/// Parse an enum from its external value, falling back to a default.
E fieldEnum(E)(Json record, string key, E defaultValue) {
  return parseEnum!E(fieldString(record, key), defaultValue);
}

/// Read a timestamp stored as stdTime (hnsecs, UTC).
SysTime fieldTime(Json record, string key) {
  return SysTime(fieldLong(record, key), UTC());
}

/// Write the TenantEntity base fields.
Json baseRecord(T)(const ref T entity) {
  auto r = Json.emptyObject;
  r["id"] = entity.id.value;
  r["tenantId"] = entity.tenantId.idText;
  r["createdBy"] = entity.createdBy.idText;
  r["createdAt"] = entity.createdAt.stdTime;
  r["updatedBy"] = entity.updatedBy.idText;
  r["updatedAt"] = entity.updatedAt.stdTime;
  return r;
}

/// Read the TenantEntity base fields.
void readBase(T)(ref T entity, Json r) {
  alias TId = typeof(entity.id);
  entity.id = TId(fieldString(r, "id"));
  entity.tenantId = tenantIdOf(fieldString(r, "tenantId"));
  entity.createdBy = userIdOf(fieldString(r, "createdBy"));
  entity.createdAt = fieldTime(r, "createdAt");
  entity.updatedBy = userIdOf(fieldString(r, "updatedBy"));
  entity.updatedAt = fieldTime(r, "updatedAt");
}
