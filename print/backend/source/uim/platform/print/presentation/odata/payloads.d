/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Validated payload (see ODataEngine.validatePayload) → commands.
module uim.platform.print.presentation.odata.payloads;

import std.traits : FieldNameTuple;
import uim.platform.print;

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
          __traits(getMember, c.values, name) = cast(int) longOf(p, api);
        else static if (is(M == long))
          __traits(getMember, c.values, name) = longOf(p, api);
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

/// Upload a document and submit a task (SubmitPrintJob, REST POST /print).
PrintJobCommand printJobCommandOf(const RequestContext ctx, bool enforce, Json p) {
  PrintJobCommand c;
  c.tenantId = tenantOf(ctx);
  c.caller = callerOf(ctx, enforce);
  changesOf!DocumentInput(p).applyTo(c.document);
  c.task = changesOf!TaskInput(p);
  return c;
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
    throw PrtException.invalid("error.required", "@field." ~ name);
  return id;
}

///
unittest {
  auto c = changesOf!PrinterInput(Json(["supportedFormats": Json("pdf\nzpl"), "colorCapable": Json("true"), "port": Json("9100")]));
  assert(c.has("supportedFormats") && c.values.supportedFormats == ["pdf", "zpl"] && c.values.colorCapable);
  assert(c.values.port == 9100 && !c.has("name"));
  auto t = changesOf!TaskInput(Json(["copies": Json(2)]));
  assert(t.has("copies") && t.values.copies == 2);
  assert(listOf(Json(["roles": Json("Viewer, Operator")]), "roles") == ["Viewer", "Operator"]);
  assert(callerOf(RequestContext.local("t", "cli", "ada"), false).trusted);
  assert(failsWith(PrtErrorKind.invalid, () { idParam(Json.emptyObject); }));
}
