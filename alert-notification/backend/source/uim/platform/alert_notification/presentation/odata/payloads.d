/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Validated payload (see ODataEngine.validatePayload) → commands.
module uim.platform.alert_notification.presentation.odata.payloads;

import std.traits : FieldNameTuple;
import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

TenantId tenantOf(const RequestContext ctx) {
  return TenantId(ctx.tenantId);
}

UserId actorOf(const RequestContext ctx) {
  return UserId(ctx.actor);
}

/// The use case caller: with scope enforcement (HTTP with authentication)
/// the scopes of the token, otherwise a trusted caller (open mode, CLI, GUI).
Caller callerOf(const RequestContext ctx, bool enforce) {
  return enforce ? Caller.withScopes(ctx.actor, ctx.scopes) : Caller.system(ctx.actor);
}

string textOf(Json p, string key) {
  return key in p && p[key].type == Json.Type.string ? p[key].get!string : "";
}

/// A text member; JSON objects and arrays (contents sent as JSON) become their text.
string textOrJsonOf(Json p, string key) @trusted {
  if (key !in p)
    return "";
  auto v = p[key];
  if (v.type == Json.Type.string)
    return v.get!string;
  if (v.type == Json.Type.object || v.type == Json.Type.array)
    return v.toString;
  return "";
}

bool has(Json p, string key) {
  return (key in p) !is null;
}

bool boolOf(Json p, string key, bool fallback = false) {
  if (key !in p)
    return fallback;
  auto v = p[key];
  if (v.type == Json.Type.bool_)
    return v.get!bool;
  if (v.type == Json.Type.string)
    return ["true", "yes", "1", "x"].canFind(v.get!string.strip.toLower);
  return fallback;
}

long longOf(Json p, string key, long fallback = 0) {
  if (key !in p)
    return fallback;
  auto v = p[key];
  if (v.type == Json.Type.int_)
    return v.get!long;
  if (v.type == Json.Type.float_)
    return cast(long) v.get!double;
  if (v.type == Json.Type.string) {
    try
      return v.get!string.strip.to!long;
    catch (Exception) {
    }
  }
  return fallback;
}

/// A number (int, float or numeric text); NaN if missing or not a number.
double doubleOf(Json p, string key) {
  if (key !in p)
    return double.nan;
  auto v = p[key];
  if (v.type == Json.Type.int_)
    return cast(double) v.get!long;
  if (v.type == Json.Type.float_)
    return v.get!double;
  if (v.type == Json.Type.string) {
    try
      return v.get!string.strip.to!double;
    catch (Exception) {
    }
  }
  return double.nan;
}

/// Array of strings (a single string is split at new lines and commas).
string[] textsOf(Json p, string key) @trusted {
  if (key !in p)
    return null;
  auto v = p[key];
  if (v.type == Json.Type.string)
    return v.get!string.splitter!(c => c == '\n' || c == ',').map!(s => s.strip.idup).filter!(s => s.length > 0).array;
  string[] values;
  if (v.type == Json.Type.array)
    foreach (item; v.get!(Json[]))
      if (item.type == Json.Type.string && item.get!string.strip.length > 0)
        values ~= item.get!string.strip;
  return values;
}

/// The members of T present in the payload (PATCH semantics). Members
/// ending in "_" are sent under their API name ("scope" → scope_).
Changes!T changesOf(T)(Json p) @trusted {
  Changes!T c;
  static foreach (name; FieldNameTuple!T) {
    {
      enum api = apiName(name);
      if (has(p, api)) {
        alias M = typeof(__traits(getMember, c.values, name));
        static if (is(M == string))
          __traits(getMember, c.values, name) = textOrJsonOf(p, api);
        else static if (is(M == string[]))
          __traits(getMember, c.values, name) = textsOf(p, api);
        else static if (is(M == bool))
          __traits(getMember, c.values, name) = boolOf(p, api);
        else static if (is(M == int))
          __traits(getMember, c.values, name) = cast(int) integerOf(p, api);
        else static if (is(M == long))
          __traits(getMember, c.values, name) = integerOf(p, api);
        else static if (is(M == double))
          __traits(getMember, c.values, name) = numberOf(p, api);
        else
          static assert(false, "unsupported member type of " ~ T.stringof ~ "." ~ name);
        c.set(name);
      }
    }
  }
  return c;
}

CreateCommand!TInput createCommandOf(TInput)(const RequestContext ctx, bool enforce, Json p) {
  CreateCommand!TInput c;
  c.tenantId = tenantOf(ctx);
  c.caller = callerOf(ctx, enforce);
  c.id = textOf(p, "id");
  c.input = changesOf!TInput(p);
  return c;
}

UpdateCommand!TInput updateCommandOf(TInput)(const RequestContext ctx, bool enforce, string key, Json p) {
  UpdateCommand!TInput c;
  c.tenantId = tenantOf(ctx);
  c.caller = callerOf(ctx, enforce);
  c.id = key;
  c.changes = changesOf!TInput(p);
  return c;
}

CreateUserRequest createUserRequest(const RequestContext ctx, Json p) {
  CreateUserRequest r;
  r.tenantId = tenantOf(ctx);
  r.actor = actorOf(ctx);
  r.id = textOf(p, "id");
  r.displayName = textOf(p, "displayName");
  r.email = textOf(p, "email");
  if (has(p, "language") && textOf(p, "language").length)
    r.language = textOf(p, "language");
  r.password = textOf(p, "password");
  r.roles = listOf(p, "roles");
  r.locked = boolOf(p, "locked");
  return r;
}

UpdateUserRequest updateUserRequest(const RequestContext ctx, string key, Json p) {
  UpdateUserRequest r;
  r.tenantId = tenantOf(ctx);
  r.actor = actorOf(ctx);
  r.id = key;
  if (has(p, "displayName"))
    r.displayName = textOf(p, "displayName");
  if (has(p, "email"))
    r.email = textOf(p, "email");
  if (has(p, "language"))
    r.language = textOf(p, "language");
  if (has(p, "password") && textOf(p, "password").length)
    r.password = textOf(p, "password");
  if (has(p, "roles"))
    r.roles = listOf(p, "roles");
  if (has(p, "locked"))
    r.locked = boolOf(p, "locked");
  return r;
}

/// A required or optional number member: invalid (400) if it is not a number;
/// null → 0.
double numberOf(Json p, string key) {
  import std.math : isNaN;

  if (p[key].type == Json.Type.null_)
    return 0;
  auto v = doubleOf(p, key);
  if (isNaN(v))
    throw AnsException.invalid("error.invalidValue", "@field." ~ key, p[key].toString, "number");
  return v;
}

/// A whole number member: invalid (400) if it is not one; null → 0.
long integerOf(Json p, string key) {
  import std.math : isNaN, trunc;

  if (p[key].type == Json.Type.null_)
    return 0;
  auto v = doubleOf(p, key);
  if (isNaN(v) || trunc(v) != v || v > long.max || v < long.min)
    throw AnsException.invalid("error.invalidValue", "@field." ~ key, p[key].toString, "integer");
  return cast(long) v;
}

/// Short lists (roles, scopes): an array, or a text split at new lines, commas and blanks.
string[] listOf(Json p, string key) @trusted {
  if (key in p && p[key].type == Json.Type.string)
    return p[key].get!string.splitter!(c => c == '\n' || c == ',' || c == ' ' || c == ';')
      .map!(s => s.strip.idup).filter!(s => s.length > 0).array;
  return textsOf(p, key);
}

/// A required parameter of an action.
string idParam(Json p, string name = "id") {
  auto id = textOf(p, name).strip;
  if (id.length == 0)
    throw AnsException.invalid("error.required", "@field." ~ name);
  return id;
}

/// Accept the producer format of SAP Alert Notification next to the flat
/// one: "affectedResource" {name, type, instance, tags} becomes
/// resourceName / resourceType / resourceInstance (its tags join the event
/// tags), a tags object {"k": "v"} becomes ["k=v"], upper case enum values
/// ("ERROR") are kept (parsing ignores case) and "eventTimestamp" in unix
/// seconds becomes an ISO timestamp. Other members stay untouched.
Json normalizeEventPayload(Json p) @trusted {
  import std.datetime.systime : unixTimeToStdTime;

  if (!p.isObject)
    return p;
  auto j = p.clone;
  string[] tags;
  void addTags(Json t) {
    if (t.type == Json.Type.object)
      foreach (string k, v; t)
        tags ~= k ~ "=" ~ (v.type == Json.Type.string ? v.get!string : v.toString);
    else if (t.type == Json.Type.array)
      foreach (v; t)
        if (v.type == Json.Type.string)
          tags ~= v.get!string;
  }

  if ("tags" in j && j["tags"].type != Json.Type.string)
    addTags(j["tags"]);
  else if ("tags" in j)
    tags ~= textsOf(j, "tags");
  if ("affectedResource" in j && j["affectedResource"].type == Json.Type.object) {
    auto r = j["affectedResource"];
    foreach (member, field; ["name": "resourceName", "type": "resourceType", "instance": "resourceInstance"])
      if (member in r && r[member].type == Json.Type.string && field !in j)
        j[field] = r[member];
    if ("tags" in r)
      addTags(r["tags"]);
    j.remove("affectedResource");
  }
  if ("tags" in j || tags.length)
    j["tags"] = texts(tags);
  if ("eventTimestamp" in j && (j["eventTimestamp"].type == Json.Type.int_ || j["eventTimestamp"].type == Json.Type.float_)) {
    auto seconds = j["eventTimestamp"].type == Json.Type.int_ ? j["eventTimestamp"].get!long
      : cast(long) j["eventTimestamp"].get!double;
    j["eventTimestamp"] = isoTimeText(SysTime(unixTimeToStdTime(seconds), UTC()).stdTime);
  }
  return j;
}

///
unittest {
  auto c = changesOf!ConditionInput(Json(["labels": Json("ops\nprod"), "name": Json("Crit"), "mandatory": Json("yes")]));
  assert(c.has("labels") && c.values.labels == ["ops", "prod"] && c.has("name") && !c.has("predicate"));
  assert(c.values.mandatory);
  auto a = changesOf!ActionInput(Json(["type": Json("slack")]));
  assert(a.has("type_") && a.values.type_ == "slack", "D keywords: type_ is sent as type");
  assert(listOf(Json(["roles": Json("Viewer, AlertOperator")]), "roles") == ["Viewer", "AlertOperator"]);
  assert(failsWith(AnsErrorKind.invalid, () { idParam(Json.emptyObject); }));
  assert(callerOf(RequestContext.local("t", "cli", "ada"), false).trusted);

  auto ans = parseJsonString(`{"eventType":"DeploymentFailed","severity":"ERROR","category":"EXCEPTION",
    "subject":"x","eventTimestamp":1767225600,"tags":{"team":"platform"},
    "affectedResource":{"name":"orders","type":"app","instance":"orders-0","tags":{"env":"prod"}}}`);
  auto n = normalizeEventPayload(ans);
  assert(n["resourceName"].get!string == "orders" && n["resourceInstance"].get!string == "orders-0");
  assert("affectedResource" !in n && n["tags"].length == 2 && n["tags"][1].get!string == "env=prod", n.toString);
  assert(n["eventTimestamp"].get!string == "2026-01-01T00:00:00Z", n.toString);
  assert(normalizeEventPayload(Json(["subject": Json("flat")]))["subject"].get!string == "flat");
}
