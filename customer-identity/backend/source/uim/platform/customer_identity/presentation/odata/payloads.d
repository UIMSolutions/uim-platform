/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Validated payload (see ODataEngine.validatePayload) → commands.
module uim.platform.customer_identity.presentation.odata.payloads;

import std.traits : FieldNameTuple;
import uim.platform.customer_identity;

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
    throw CidException.invalid("error.invalidValue", "@field." ~ key, p[key].toString, "number");
  return v;
}

/// A whole number member: invalid (400) if it is not one; null → 0.
long integerOf(Json p, string key) {
  import std.math : isNaN, trunc;

  if (p[key].type == Json.Type.null_)
    return 0;
  auto v = doubleOf(p, key);
  if (isNaN(v) || trunc(v) != v || v > long.max || v < long.min)
    throw CidException.invalid("error.invalidValue", "@field." ~ key, p[key].toString, "integer");
  return cast(long) v;
}

/// Short lists (roles, scopes): an array, or a text split at new lines, commas and blanks.
string[] listOf(Json p, string key) @trusted {
  if (key in p && p[key].type == Json.Type.string)
    return p[key].get!string.splitter!(c => c == '\n' || c == ',' || c == ' ' || c == ';')
      .map!(s => s.strip.idup).filter!(s => s.length > 0).array;
  return textsOf(p, key);
}

/// Input values of an action: "key=value" lines in a text (one per line),
/// an array of such lines or a JSON object {key: value}.
string[] inputLines(Json p, string key) @trusted {
  if (key !in p)
    return null;
  auto v = p[key];
  string[] lines;
  if (v.type == Json.Type.string)
    return v.get!string.splitter('\n').map!(s => s.strip.idup).filter!(s => s.length > 0).array;
  if (v.type == Json.Type.array)
    foreach (item; v.get!(Json[]))
      if (item.type == Json.Type.string && item.get!string.strip.length)
        lines ~= item.get!string.strip;
  if (v.type == Json.Type.object)
    foreach (string k, x; v)
      lines ~= k ~ "=" ~ (x.type == Json.Type.string ? x.get!string : x.toString);
  return lines;
}

/// Event data: a JSON object (or its text) of scalar values.
string[string] eventData(Json p, string key) @trusted {
  string[string] data;
  if (key !in p || p[key].type == Json.Type.null_)
    return data;
  auto v = p[key];
  if (v.type == Json.Type.string) {
    if (v.get!string.strip.length == 0)
      return data;
    try
      v = parseJsonString(v.get!string);
    catch (Exception)
      throw CidException.invalid("error.jsonObject", "@field.data");
  }
  if (v.type != Json.Type.object)
    throw CidException.invalid("error.jsonObject", "@field.data");
  foreach (string k, x; v)
    data[k] = x.type == Json.Type.string ? x.get!string : x.toString;
  return data;
}

/// A content document: a JSON object or its text.
Json contentOf(Json p, string key) @trusted {
  auto v = p[key];
  if (v.type == Json.Type.string) {
    try
      return parseJsonString(v.get!string);
    catch (Exception)
      throw CidException.invalid("error.requestJson");
  }
  return v;
}

/// A required parameter of an action.
string idParam(Json p, string name = "id") {
  auto id = textOf(p, name).strip;
  if (id.length == 0)
    throw CidException.invalid("error.required", "@field." ~ name);
  return id;
}

///
unittest {
  auto c = changesOf!CatalogInput(Json(["labels": Json("shop\nprod"), "name": Json("Ops"), "version": Json("2.0.0")]));
  assert(c.has("labels") && c.values.labels == ["shop", "prod"] && c.has("name") && !c.has("description"));
  assert(c.has("version_") && c.values.version_ == "2.0.0", "D keywords: version_ is sent as version");
  auto p = changesOf!CommandInput(Json(["timeoutSeconds": Json(60), "deprecated": Json("no"),
      "steps": Json([Json(["name": Json("a"), "kind": Json("echo")])])]));
  assert(p.values.timeoutSeconds == 60 && !p.values.deprecated_ && p.values.steps.canFind(`"kind":"echo"`));
  assert(failsWith(CidErrorKind.invalid, () { changesOf!CommandInput(Json(["timeoutSeconds": Json(1.5)])); }));
  assert(inputLines(Json(["input": Json("a=1\n b = 2 \n")]), "input") == ["a=1", "b = 2"]);
  assert(inputLines(Json(["input": Json(["x": Json(3)])]), "input") == ["x=3"]);
  assert(eventData(Json(["data": Json(`{"severity":"HIGH","n":2}`)]), "data") == ["severity": "HIGH", "n": "2"]);
  assert(failsWith(CidErrorKind.invalid, () { eventData(Json(["data": Json("[1]")]), "data"); }));
  assert(listOf(Json(["roles": Json("Viewer, Developer")]), "roles") == ["Viewer", "Developer"]);
  assert(failsWith(CidErrorKind.invalid, () { idParam(Json.emptyObject); }));
  assert(callerOf(RequestContext.local("t", "cli", "ada"), false).trusted);
}
