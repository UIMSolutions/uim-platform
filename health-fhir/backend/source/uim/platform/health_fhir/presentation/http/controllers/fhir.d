/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HL7 FHIR R4 REST API (default /fhir/R4), JSON only:
///
///   GET    /metadata                    CapabilityStatement (public)
///   GET    /{type}?param=…              search (also POST /{type}/_search) → Bundle
///   POST   /{type}                      create → 201
///   GET    /{type}/{id}                 read
///   PUT    /{type}/{id}                 update, or create under the id → 201
///   DELETE /{type}/{id}                 → 204
///   GET    /Patient/{id}/$everything    the patient and all records about them → Bundle
///
/// Versions are ETags (W/"3"): If-Match makes PUT and DELETE conditional (412).
/// Unknown search parameters are refused unless "Prefer: handling=lenient".
/// Errors are OperationOutcomes. Authentication, tenants, scopes and languages
/// are the ones of the other APIs.
module uim.platform.health_fhir.presentation.http.controllers.fhir;

import vibe.http.common : HTTPMethod;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerRequestDelegate, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

enum string fhirContentType = "application/fhir+json; charset=utf-8";

/// {"resourceType":"OperationOutcome", …} with one issue.
Json operationOutcome(string code, string message) {
  auto issue = Json(["severity": Json("error"), "code": Json(code), "diagnostics": Json(message)]);
  return Json(["resourceType": Json("OperationOutcome"), "issue": Json([issue])]);
}

/// A searchset Bundle with paging links (base = "" without links: CLI).
Json searchBundle(string base, string type, FhirSearchResult r) @trusted {
  import vibe.textfilter.urlencode : urlEncode;

  auto j = Json.emptyObject;
  j["resourceType"] = "Bundle";
  j["type"] = "searchset";
  j["total"] = r.total;
  string link(size_t offset) {
    auto query = r.used.filter!(p => p.name != "_offset").map!(p => urlEncode(p.name) ~ "=" ~ urlEncode(p.value)).array;
    if (!r.used.any!(p => p.name == "_count") && !r.countOnly)
      query ~= "_count=" ~ r.count.to!string;
    if (offset)
      query ~= "_offset=" ~ offset.to!string;
    return base ~ "/" ~ type ~ (query.length ? "?" ~ query.join("&") : "");
  }

  if (base.length) {
    auto links = Json.emptyArray;
    void add(string relation, size_t offset) {
      links ~= Json(["relation": Json(relation), "url": Json(link(offset))]);
    }

    add("self", r.offset);
    if (!r.countOnly) {
      if (r.offset + r.count < r.total)
        add("next", r.offset + r.count);
      if (r.offset > 0)
        add("previous", r.offset > r.count ? r.offset - r.count : 0);
    }
    j["link"] = links;
  }
  if (r.entries.length)
    j["entry"] = bundleEntries(base, r.entries);
  return j;
}

private Json bundleEntries(string base, FhirRecord[] records) @trusted {
  auto entries = Json.emptyArray;
  foreach (e; records) {
    auto entry = Json(["resource": e.resource, "search": Json(["mode": Json("match")])]);
    if (base.length)
      entry["fullUrl"] = base ~ "/" ~ e.type ~ "/" ~ e.id;
    entries ~= entry;
  }
  return entries;
}

/// "a=1&b=x%20y" → parameters (repeated names stay).
FhirParameter[] fhirParametersOf(string query) {
  import vibe.textfilter.urlencode : urlDecode;

  FhirParameter[] parameters;
  foreach (part; query.split("&")) {
    if (part.length == 0)
      continue;
    auto eq = part.indexOf('=');
    auto name = eq < 0 ? part : part[0 .. eq], value = eq < 0 ? "" : part[eq + 1 .. $];
    try
      parameters ~= FhirParameter(urlDecode(name), urlDecode(value.replace("+", " ")));
    catch (Exception)
      throw HealthFhirException.invalid("error.searchValue", name, value);
  }
  return parameters;
}

private class FhirFailure : Exception {
  int status;
  string code;

  this(int status, string code, string key, string[] args = null) {
    super(renderMessage(currentLanguage, key, args));
    this.status = status;
    this.code = code;
  }
}

class FhirController {
  protected HealthFhirPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxCount;
  protected size_t maxBody;
  protected string startedAt;

  this(HealthFhirPorts ports, SecuritySetup security, string fhirPath = "/fhir/R4", string serviceVersion = "3.0.0",
    size_t maxCount = 500, size_t maxBody = 4 * 1024 * 1024) {
    this.ports = ports;
    this.security = security;
    root = "/" ~ fhirPath.strip("/");
    this.serviceVersion = serviceVersion;
    this.maxCount = maxCount ? maxCount : 1000;
    this.maxBody = maxBody;
    startedAt = isoTimeText(nowStdTime());
  }

  /// The state of one call.
  private struct Call {
    HTTPServerRequest req;
    TenantId tenant;
    Caller caller;
    string base; /// absolute address of the API
    int status = 200;
    string etag;
    string lastModified;
    string location;
    bool minimal; /// Prefer: return=minimal

    string param(string name) @trusted {
      return req.params.get(name, "");
    }

    string header(string name) @trusted {
      return req.headers.get(name, "");
    }
  }

  void registerRoutes(URLRouter router) {
    router.get(root ~ "/metadata", (HTTPServerRequest req, HTTPServerResponse res) @safe {
      serve(req, res, false, (ref Call c) => capabilityStatement(c.base));
    });
    router.get(root ~ "/Patient/:id/$everything", handler((ref Call c) => everything(c)));
    router.post(root ~ "/:type/_search", handler((ref Call c) => search(c, c.req.queryString ~ "&" ~ bodyText(c))));
    router.get(root ~ "/:type", handler((ref Call c) => search(c, c.req.queryString)));
    router.post(root ~ "/:type", handler((ref Call c) {
      auto port = portOf(c);
      if (c.header("If-None-Exist").length) // ignoring it could create duplicates
        throw new FhirFailure(400, "not-supported", "error.conditionalCreate");
      auto r = port.createResource(c.tenant, resourceBody(c), c.caller);
      c.status = 201;
      c.location = c.base ~ "/" ~ r.type ~ "/" ~ r.id;
      return answer(c, r);
    }));
    router.get(root ~ "/:type/:id", handler((ref Call c) => answer(c, portOf(c).read(c.tenant, c.param("id"), c.caller))));
    router.put(root ~ "/:type/:id", handler((ref Call c) {
      auto r = portOf(c).saveResource(c.tenant, c.param("id"), resourceBody(c), expectedVersion(c), c.caller);
      if (r.created) {
        c.status = 201;
        c.location = c.base ~ "/" ~ r.type ~ "/" ~ r.id;
      }
      return answer(c, r);
    }));
    router.delete_(root ~ "/:type/:id", handler((ref Call c) {
      portOf(c).removeResource(c.tenant, c.param("id"), expectedVersion(c), c.caller);
      c.status = 204;
      return Json(null);
    }));
    router.any(root ~ "/*", handler((ref Call c) @safe {
      throw new FhirFailure(404, "not-supported", "error.notFound", ["@term.resource", c.req.requestPath.toString]);
      return Json(null); // the type of the handler
    }));
  }

  // ── interactions ────────────────────────────────────────────────────────

  private Json search(ref Call c, string query) {
    auto port = portOf(c);
    auto lenient = c.header("Prefer").canFind("handling=lenient");
    return searchBundle(c.base, port.resourceType, port.search(c.tenant, fhirParametersOf(query), lenient, maxCount, c.caller));
  }

  private Json everything(ref Call c) {
    auto id = c.param("id");
    auto records = [ports.fhir["Patient"].read(c.tenant, id, c.caller)];
    foreach (type; fhirTypes)
      records ~= ports.fhir[type].ofPatient(c.tenant, id, c.caller);
    auto j = Json(["resourceType": Json("Bundle"), "type": Json("searchset"), "total": Json(records.length)]);
    j["link"] = Json([Json(["relation": Json("self"), "url": Json(c.base ~ "/Patient/" ~ id ~ "/$everything")])]);
    j["entry"] = bundleEntries(c.base, records);
    return j;
  }

  private Json answer(ref Call c, FhirRecord r) {
    c.etag = `W/"` ~ r.revision.to!string ~ `"`;
    c.lastModified = httpDate(r.updatedAt);
    c.minimal = c.status == 201 || c.req.method == HTTPMethod.PUT ? c.header("Prefer").canFind("return=minimal") : false;
    return r.resource;
  }

  private IFhirResource portOf(ref Call c) {
    auto type = c.param("type");
    if (auto port = type in ports.fhir)
      return *port;
    throw new FhirFailure(404, "not-supported", "error.unknownType", [type, fhirTypes.join(", ")]);
  }

  /// If-Match: W/"3" → "3"
  private static string expectedVersion(ref Call c) {
    auto text = c.header("If-Match").strip;
    if (text.length == 0 || text == "*")
      return "";
    if (text.startsWith("W/"))
      text = text[2 .. $];
    return text.strip(`"`);
  }

  private string bodyText(ref Call c) @trusted {
    try
      return c.req.bodyReader.readAllUTF8(false, maxBody);
    catch (Exception)
      throw new FhirFailure(413, "too-long", "error.tooLarge", ["Body", maxBody.to!string]);
  }

  private Json resourceBody(ref Call c) {
    if (c.header("Content-Type").toLower.canFind("xml"))
      throw new FhirFailure(415, "not-supported", "error.notAcceptable");
    return HealthFhirApiController.parseBody(bodyText(c));
  }

  // ── protocol ────────────────────────────────────────────────────────────

  private HTTPServerRequestDelegate handler(Json delegate(ref Call) @safe action) {
    return (HTTPServerRequest req, HTTPServerResponse res) @safe { serve(req, res, true, action); };
  }

  private void serve(HTTPServerRequest req, HTTPServerResponse res, bool authenticated, scope Json delegate(ref Call) @safe action)
  @trusted {
    Json body;
    Call c;
    c.req = req;
    c.base = req.fullURL.toString[0 .. req.fullURL.toString.indexOf(root) + root.length];
    string code;
    try {
      auto accept = req.query.get("_format", req.headers.get("Accept", "")).toLower;
      if (accept.canFind("xml") && !accept.canFind("json") && !accept.canFind("*/*"))
        throw new FhirFailure(406, "not-supported", "error.notAcceptable");
      auto ctx = security.resolve(req, "fhir");
      if (authenticated && security.requireAuthentication && !ctx.authenticated)
        throw new FhirFailure(401, "login", "auth.tokenRequired");
      c.tenant = tenantOf(ctx);
      c.caller = security.callerOf(ctx);
      body = action(c);
    } catch (FhirFailure e) {
      c = Call(req);
      c.status = e.status;
      body = operationOutcome(e.code, e.msg);
    } catch (HealthFhirException e) {
      c = Call(req);
      c.status = e.key == versionConflict ? 412 : statusOf(e.kind);
      body = operationOutcome(issueCode(e.kind), localizedMessage(e));
    } catch (Exception e) {
      auto requestId = newResourceId();
      c = Call(req);
      c.status = 500;
      body = operationOutcome("exception", localizedMessage(new Exception("Internal error")) ~ " (" ~ requestId ~ ")");
      logServiceEvent("error", "unhandled FHIR error", Json([
          "path": Json(req.requestPath.toString), "error": Json(e.msg), "requestId": Json(requestId)
        ]));
    }
    res.headers["Cache-Control"] = "no-store";
    if (c.etag.length)
      res.headers["ETag"] = c.etag;
    if (c.lastModified.length)
      res.headers["Last-Modified"] = c.lastModified;
    if (c.location.length)
      res.headers["Location"] = c.location;
    if (c.status == 401)
      res.headers["WWW-Authenticate"] = "Bearer";
    if (c.status == 204 || c.minimal) {
      res.statusCode = c.status;
      res.writeVoidBody();
    } else
      res.writeJsonBody(body, c.status, fhirContentType);
  }

  private static string issueCode(HealthFhirErrorKind kind) pure nothrow {
    final switch (kind) {
    case HealthFhirErrorKind.invalid:
      return "invalid";
    case HealthFhirErrorKind.notFound:
      return "not-found";
    case HealthFhirErrorKind.conflict:
      return "conflict";
    case HealthFhirErrorKind.ruleViolation:
      return "business-rule";
    case HealthFhirErrorKind.unauthorized:
      return "login";
    case HealthFhirErrorKind.forbidden:
      return "forbidden";
    }
  }

  private static string httpDate(long at) @trusted {
    import vibe.inet.message : toRFC822DateTimeString;

    return toRFC822DateTimeString(at.toSysTime);
  }

  /// What the API can do — and nothing it cannot.
  Json capabilityStatement(string base) @trusted {
    Json coded(string code) {
      return Json(["code": Json(code)]);
    }

    auto resources = Json.emptyArray;
    foreach (type; fhirTypes) {
      auto r = Json.emptyObject;
      r["type"] = type;
      r["interaction"] = Json(["read", "search-type", "create", "update", "delete"].map!(i => coded(i)).array);
      r["versioning"] = "versioned-update";
      r["readHistory"] = false;
      r["updateCreate"] = true;
      r["conditionalCreate"] = false;
      r["conditionalUpdate"] = false;
      r["conditionalDelete"] = "not-supported";
      r["referencePolicy"] = Json([Json("literal"), Json("enforced")]);
      r["searchParam"] = Json(searchParametersOf(type).map!(p => Json([
          "name": Json(p.name), "type": Json(cast(string) p.type)
        ])).array);
      if (type == "Patient")
        r["operation"] = Json([Json(["name": Json("everything"), "definition": Json(
            "http://hl7.org/fhir/OperationDefinition/Patient-everything")])]);
      resources ~= r;
    }
    auto j = Json.emptyObject;
    j["resourceType"] = "CapabilityStatement";
    j["status"] = "active";
    j["date"] = startedAt;
    j["kind"] = "instance";
    j["software"] = Json(["name": Json("UIM Health FHIR"), "version": Json(serviceVersion)]);
    j["implementation"] = Json(["description": Json("UIM Health FHIR"), "url": Json(base)]);
    j["fhirVersion"] = fhirVersion;
    j["format"] = Json([Json("application/fhir+json"), Json("json")]);
    auto rest = Json(["mode": Json("server"), "resource": resources]);
    if (security.requireAuthentication)
      rest["security"] = Json(["description": Json("Bearer token of " ~ (security.mode == "xsuaa" ? "XSUAA" : "POST /auth/login"))]);
    j["rest"] = Json([rest]);
    return j;
  }
}

///
unittest {
  auto q = fhirParametersOf("name=M%C3%BCller&code=urn%3Aa%7CK&name:exact=A+B&x");
  assert(q.length == 4 && q[0].value == "Müller" && q[1].value == "urn:a|K" && q[2] == FhirParameter("name:exact", "A B"));
  FhirSearchResult r;
  r.total = 5;
  r.count = 2;
  r.offset = 2;
  r.used = [FhirParameter("name", "Ä"), FhirParameter("_count", "2")];
  auto j = searchBundle("http://x/fhir/R4", "Patient", r);
  assert(j["link"].length == 3 && j["link"][1]["url"].get!string == "http://x/fhir/R4/Patient?name=%C3%84&_count=2&_offset=4",
    j.toString);
}
