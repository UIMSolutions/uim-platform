/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// JSON requests, responses and error mapping shared by the HTTP controllers.
module uim.platform.kyma.presentation.http.responses;

import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// The JSON object of the request body ({} if empty).
Json jsonBody(HTTPServerRequest req) {
  Json b;
  try
    b = req.json;
  catch (Exception e)
    throw new ResourceError(400, "InvalidPayload", "Request body is not valid JSON: " ~ e.msg);
  if (b.type == Json.Type.undefined || b.type == Json.Type.null_)
    return Json.emptyObject;
  if (b.type != Json.Type.object)
    throw new ResourceError(400, "InvalidPayload", "Request body must be a JSON object");
  return b;
}

/// Decode a payload; wrong values are reported as 400.
T decodeBody(T)(Json body, T base = T.init) {
  try
    return decode!T(body, base);
  catch (Exception e)
    throw new ResourceError(400, "InvalidPayload", "Invalid payload: " ~ e.msg);
}

void writeJson(HTTPServerResponse res, int status, Json payload) {
  res.headers["Cache-Control"] = "no-store";
  res.headers["X-Content-Type-Options"] = "nosniff";
  res.writeBody(payload.toString, status, "application/json; charset=utf-8");
}

void writeNothing(HTTPServerResponse res) {
  res.headers["Cache-Control"] = "no-store";
  res.statusCode = 204;
  res.writeVoidBody();
}

/// { "items": [...], "count": n }
Json itemsJson(Json[] items) {
  auto arr = Json.emptyArray;
  foreach (i; items)
    arr ~= i;
  return Json.emptyObject.set("items", arr).set("count", items.length);
}

/// Error code of a business exception.
string errorCode(const KymaException e) {
  if (e.code.length > 0)
    return e.code;
  switch (e.status) {
  case 401:
    return "Unauthorized";
  case 403:
    return "Forbidden";
  case 404:
    return "NotFound";
  case 409:
    return "Conflict";
  case 422:
    return "BusinessRuleViolation";
  default:
    return "BadRequest";
  }
}

/// Run a handler and report failures with `write(status, code, message)`.
/// Unexpected errors are logged; the client only learns that one happened.
void reportingErrors(scope void delegate() @safe action,
    scope void delegate(int status, string code, string message) @safe write) {
  try
    action();
  catch (ResourceError e)
    write(e.status, e.code, e.msg);
  catch (KymaException e)
    write(e.status, errorCode(e), e.msg);
  catch (Exception e) {
    logError("kyma: request failed: %s", e.msg);
    write(500, "InternalError", "Internal error");
  }
}

/// REST flavour: { "error": { "code", "message" } }.
void respond(HTTPServerResponse res, scope void delegate() @safe action) {
  reportingErrors(action, (status, code, message) {
    writeJson(res, status, Json.emptyObject.set("error", Json.emptyObject.set("code", code).set("message", message)));
  });
}
