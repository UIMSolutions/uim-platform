/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Generic entity ⇄ snapshot record mapper. Records keep numbers for
/// timestamps (stdTime) and the external value of enumerations. Hidden fields
/// are stored, write-only fields (plain passwords) never are.
module uim.platform.agentry.persistence.mappers.entity;

import std.datetime.systime : SysTime;
import std.traits : FieldNameTuple;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct EntityMapper(T) {
  static Json toRecord(const T e) {
    auto r = Json.emptyObject;
    static foreach (name; FieldNameTuple!T) {
      static if (!fieldIs!(T, name, writeOnly)) {
        static if (kindOf!(T, name) == FieldKind.id)
          r[fieldKey(name)] = __traits(getMember, e, name).idText;
        else static if (kindOf!(T, name) == FieldKind.enumeration)
          r[fieldKey(name)] = enumValue(__traits(getMember, e, name));
        else static if (is(typeof(__traits(getMember, T.init, name)) == SysTime))
          r[fieldKey(name)] = __traits(getMember, e, name).stdTime;
        else static if (kindOf!(T, name) == FieldKind.texts)
          r[fieldKey(name)] = textsToJson(__traits(getMember, e, name));
        else
          r[fieldKey(name)] = __traits(getMember, e, name);
      }
    }
    return r;
  }

  static T fromRecord(Json r) {
    T e;
    static foreach (name; FieldNameTuple!T) {
      static if (!fieldIs!(T, name, writeOnly)) {
        {
          alias F = typeof(__traits(getMember, T.init, name));
          enum key = fieldKey(name);
          static if (kindOf!(T, name) == FieldKind.id) {
            if (fieldString(r, key).length)
              __traits(getMember, e, name) = F(fieldString(r, key));
          } else static if (kindOf!(T, name) == FieldKind.enumeration)
            __traits(getMember, e, name) = fieldEnum!F(r, key, __traits(getMember, T.init, name));
          else static if (is(F == SysTime))
            __traits(getMember, e, name) = fieldTime(r, key);
          else static if (kindOf!(T, name) == FieldKind.texts)
            __traits(getMember, e, name) = fieldStrings(r, key);
          else static if (is(F == bool))
            __traits(getMember, e, name) = fieldBool(r, key, __traits(getMember, T.init, name));
          else static if (is(F == string))
            __traits(getMember, e, name) = fieldString(r, key, __traits(getMember, T.init, name));
          else
            __traits(getMember, e, name) = cast(F) fieldLong(r, key, __traits(getMember, T.init, name));
        }
      }
    }
    return e;
  }
}

Json textsToJson(const string[] values) {
  auto a = Json.emptyArray;
  foreach (v; values)
    a ~= Json(v);
  return a;
}

///
unittest {
  mixin(ShowTest!("EntityMapper"));

  auto u = UserAccount(TenantId("t1"), UserAccountId("ada"));
  u.roles = ["viewer", "operator"];
  u.passwordHash = "hash";
  u.password = "plain";
  u.lockedUntil = 4711;
  auto r = EntityMapper!UserAccount.toRecord(u);
  assert("password" !in r && r["passwordHash"].get!string == "hash");
  auto back = EntityMapper!UserAccount.fromRecord(r);
  assert(back.id == u.id && back.roles == u.roles && back.lockedUntil == 4711 && back.createdAt == u.createdAt);
  assert(back.createdBy.isNull && back.language == "en");

  auto d = MobileDevice(TenantId("t1"), DeviceId("d1"), UserId("u1"));
  d.platform = AppPlatform.ios;
  d.pushToken = "token";
  d.lastSeenAt = 4711;
  auto copy = EntityMapper!MobileDevice.fromRecord(EntityMapper!MobileDevice.toRecord(d));
  assert(copy.platform == AppPlatform.ios && copy.pushToken == "token" && copy.lastSeenAt == 4711 && copy.createdBy == d.createdBy);

  auto v = AppVersion(TenantId("t1"));
  v.status = AppVersionStatus.deprecated_;
  auto stored = EntityMapper!AppVersion.toRecord(v);
  assert(stored["status"].get!string == "deprecated");
  assert(EntityMapper!AppVersion.fromRecord(stored).status == AppVersionStatus.deprecated_);
  // entries of the hidden kind survive a round trip, unknown members are ignored
  stored["somethingElse"] = 1;
  assert(EntityMapper!AppVersion.fromRecord(stored).id == v.id);
}
