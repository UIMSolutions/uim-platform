/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Generic conversion between entities and the JSON payloads of REST and
/// OData: entityToPayload for answers, readEntity for requests.
module uim.platform.agentry.presentation.entities;

import std.datetime.systime : SysTime;
import std.traits : FieldNameTuple;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Public JSON representation (hidden and write-only fields are left out;
/// timestamps as ISO 8601, unset ones null).
Json entityToPayload(T)(const T e) {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!T) {
    static if (!fieldIs!(T, name, hidden) && !fieldIs!(T, name, writeOnly)) {
      static if (kindOf!(T, name) == FieldKind.id)
        j[fieldKey(name)] = __traits(getMember, e, name).idText;
      else static if (kindOf!(T, name) == FieldKind.enumeration)
        j[fieldKey(name)] = enumValue(__traits(getMember, e, name));
      else static if (kindOf!(T, name) == FieldKind.timestamp)
        j[fieldKey(name)] = odataTime(__traits(getMember, e, name));
      else static if (kindOf!(T, name) == FieldKind.texts)
        j[fieldKey(name)] = textsToJson(__traits(getMember, e, name));
      else
        j[fieldKey(name)] = __traits(getMember, e, name);
    }
  }
  return j;
}

/// Overlay the members of a request payload on an entity. Members that are
/// not writable (readOnly, hidden, base fields) are ignored; the id is only
/// taken for new entities.
void readEntity(T)(ref T e, Json body, bool creating) {
  if (body.type != Json.Type.object)
    throw new PayloadException("Request body must be a JSON object");
  if (creating)
    readId(body, "id", e.id);
  static foreach (name; FieldNameTuple!T) {
    static if (!baseFields.canFind(name) && !fieldIs!(T, name, hidden) && !fieldIs!(T, name, readOnly)) {
      {
        alias F = typeof(__traits(getMember, T.init, name));
        enum key = fieldKey(name);
        static if (kindOf!(T, name) == FieldKind.id) {
          string text = __traits(getMember, e, name).idText;
          readString(body, key, text);
          __traits(getMember, e, name) = text.length ? F(text) : F.init;
        } else static if (kindOf!(T, name) == FieldKind.enumeration) {
          string text;
          readString(body, key, text);
          F value;
          if (text.length && !tryParseEnum!F(text, value))
            throw new PayloadException(key ~ " must be one of " ~ enumValues!F.join(", "));
          if (text.length)
            __traits(getMember, e, name) = value;
        } else static if (kindOf!(T, name) == FieldKind.texts)
          readTexts(body, key, __traits(getMember, e, name));
        else static if (kindOf!(T, name) == FieldKind.timestamp)
          readTime(body, key, __traits(getMember, e, name));
        else static if (is(F == bool))
          readBool(body, key, __traits(getMember, e, name));
        else static if (is(F == string))
          readString(body, key, __traits(getMember, e, name));
        else {
          long number = __traits(getMember, e, name);
          readLong(body, key, number);
          if (number < F.min || number > F.max)
            throw new PayloadException(key ~ " is out of range");
          __traits(getMember, e, name) = cast(F) number;
        }
      }
    }
  }
}

///
unittest {
  mixin(ShowTest!("entity payloads"));

  auto u = UserAccount(TenantId("t1"), UserAccountId("ada"));
  u.passwordHash = "secret hash";
  u.password = "secret";
  auto j = entityToPayload(u);
  assert(!j.toString.canFind("secret") && j["lockedUntil"].type == Json.Type.null_);

  // system fields cannot be written by a request
  readEntity(u, parseJsonString(`{"id": "eve", "tenantId": "t2", "passwordHash": "x", "lockedUntil": 5, "roles": ["viewer"], "locked": true}`), false);
  assert(u.id.value == "ada" && u.tenantId.value == "t1" && u.passwordHash == "secret hash" && u.lockedUntil == 0);
  assert(u.roles == ["viewer"] && u.locked);

  bool failed;
  try {
    PushMessage m;
    readEntity(m, parseJsonString(`{"scope": "galaxy"}`), true);
  } catch (PayloadException)
    failed = true;
  assert(failed);
}
