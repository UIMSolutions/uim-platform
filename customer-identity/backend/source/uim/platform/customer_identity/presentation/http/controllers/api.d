/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API under <root>/customer-identity (default /api/v1/customer-identity).
/// Every management call goes through the OData engine, so REST, OData,
/// CLI and GUI validate, authorize and answer alike.
///
///   GET    /<resource>[?$filter=…&$orderby=…&$top=…&$skip=…&$search=…]   → {count, resources}
///   GET    /<resource>/{id}
///   POST   /<resource>                                                  → 201
///   PUT    /<resource>/{id}      (also PATCH; partial update)
///   DELETE /<resource>/{id}                                             → 204
///
///   resources: customers, identities (link and unlink), sessions,
///   consents and events (read: actions change them), statements,
///   providers, screensets, policies, applications, tenants (provider
///   tenant), users, roles, logs (read only)
///
///   Customer flows (Authenticate; the client defaults to the HTTP request)
///   POST   /flows/register {email, password, firstName, …, consents: [ids]}  → 201
///   POST   /flows/verify {email, code}  |  /flows/verification {email}
///   POST   /flows/login {email, password}  → {token, sessionId, pendingConsents, …}
///   POST   /flows/social-login {providerId, externalId, claims: {…}}
///   POST   /flows/session {token}  |  /flows/logout {token}
///   POST   /flows/password-reset {email}  |  /flows/password-reset/complete {email, code, newPassword}
///   POST   /flows/password {token, currentPassword, newPassword}
///   POST   /flows/consent {token, statementId, grant}
///   Customer care (Support) and data protection (Manage)
///   POST   /customers/{id}/lock {reason} | unlock | verify | password-reset
///   POST   /customers/{id}/revoke-sessions {reason}  |  /sessions/{id}/revoke {reason}
///   POST   /customers/{id}/consents/grant | withdraw {statementId, note}
///   GET    /customers/{id}/export  → all data of the customer (Manage)
///   Configuration (Configure)
///   POST   /screensets/{id}/publish  |  /policies/{id}/activate
///   POST   /applications/{id}/secret  → the new secret
///   Children
///   GET    /customers/{id}/identities | sessions | consents | events
///   GET    /providers/{id}/identities;  /statements/{id}/consents
///   Operations
///   POST   /logs/purge | /housekeeping | /demo-data
///   Header of the UI
///   GET    /notifications          → {count, resources} in the caller's language
///   GET    /search?q=…&top=…       → {count, resources}
///   GET    /statistics | /capabilities | /meta
///
/// Errors answer {"error": {code, message, requestId, target}} with
/// 400/401/403/404/405/409/413/422/500; messages in the caller's language.
module uim.platform.customer_identity.presentation.http.controllers.api;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// REST resource path → entity set.
enum string[string] restResources = [
    "customers": "Customers", "identities": "Identities", "sessions": "Sessions", "consents": "Consents",
    "events": "CustomerEvents", "statements": "ConsentStatements", "providers": "IdentityProviders",
    "screensets": "ScreenSets", "policies": "SitePolicies", "applications": "ServiceAccounts", "tenants": "Tenants",
    "users": "Users", "roles": "Roles", "logs": "LogEntries"
  ];

/// The state of one REST call.
struct ApiCall {
  RequestContext ctx;
  HTTPServerRequest req;
  HTTPServerResponse res;
  Json body;
  int status = 200;

  string param(string name) @trusted {
    return req.params.get(name, "");
  }

  string header(string name) @trusted {
    return req.headers.get(name, "");
  }

  string query(string name, string fallback = "") @trusted {
    return req.query.get(name, fallback);
  }

  string[string] queryOptions() @trusted {
    string[string] o;
    foreach (k, v; req.query.byKeyValue)
      if (k.startsWith("$"))
        o[k] = v;
    return o;
  }
}

class CidApiController {
  protected ODataEngine engine;
  protected CidPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected string serviceVersion;
  protected size_t maxBody;
  protected Json capabilities;

  this(ODataEngine engine, CidPorts ports, SecuritySetup security, string apiPath = "/api/v1",
    string serviceVersion = "2.0.0", size_t maxBody = 16 * 1024 * 1024, Json capabilities = Json.emptyObject) {
    this.engine = engine;
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/customer-identity";
    this.serviceVersion = serviceVersion;
    this.maxBody = maxBody;
    this.capabilities = capabilities;
  }

  void registerRoutes(URLRouter router) {
    route(router, "GET", "/meta", (ref ApiCall c) => meta());
    route(router, "GET", "/capabilities", (ref ApiCall c) => capabilities);
    route(router, "GET", "/statistics", (ref ApiCall c) => engine.read(c.ctx, "Statistics", ""));
    route(router, "POST", "/demo-data", (ref ApiCall c) => engine.invoke(c.ctx, "SeedDemoData", Json.emptyObject));
    route(router, "POST", "/logs/purge", (ref ApiCall c) => engine.invoke(c.ctx, "PurgeLogs", Json.emptyObject));
    route(router, "POST", "/housekeeping", (ref ApiCall c) => engine.invoke(c.ctx, "RunHousekeeping", Json.emptyObject));
    // customer flows
    flow(router, "register", "RegisterCustomer", 201, "email", "password", "firstName", "lastName", "phone", "locale",
      "country", "birthDate", "profileData", "consents");
    flow(router, "verify", "VerifyEmail", 200, "email", "code");
    flow(router, "verification", "SendVerification", 200, "email");
    flow(router, "login", "LoginCustomer", 200, "email", "password");
    flow(router, "social-login", "SocialLogin", 200, "providerId", "externalId", "claims");
    flow(router, "session", "ValidateSession", 200, "token");
    flow(router, "logout", "LogoutCustomer", 200, "token");
    flow(router, "password-reset", "RequestPasswordReset", 200, "email");
    flow(router, "password-reset/complete", "CompletePasswordReset", 200, "email", "code", "newPassword");
    flow(router, "password", "ChangeCustomerPassword", 200, "token", "currentPassword", "newPassword");
    flow(router, "consent", "DecideOwnConsent", 200, "token", "statementId", "grant");
    route(router, "GET", "/customers/:id/export", (ref ApiCall c) @trusted {
      auto r = engine.invoke(c.ctx, "ExportCustomer", Json(["id": Json(c.param("id"))]));
      return parseJsonString(r["content"].get!string);
    });
    consentDecision(router, "grant", "GrantConsent");
    consentDecision(router, "withdraw", "WithdrawConsent");
    // header of the UI
    route(router, "GET", "/notifications", (ref ApiCall c) => list(ports.notifications.list(tenantOf(c.ctx), caller(c),
      currentLanguage).map!(n => notificationRow(n)).array));
    route(router, "GET", "/search", (ref ApiCall c) {
      size_t top = 20;
      try
        top = c.query("top", "20").to!size_t;
      catch (Exception) {
      }
      return list(ports.search.search(tenantOf(c.ctx), c.query("q"), top, caller(c)).map!(h => searchHitRow(h)).array);
    });
    // operations
    operation(router, "customers", "lock", "LockCustomer", "reason");
    operation(router, "customers", "unlock", "UnlockCustomer");
    operation(router, "customers", "verify", "VerifyCustomer");
    operation(router, "customers", "password-reset", "SendPasswordReset");
    operation(router, "customers", "revoke-sessions", "RevokeCustomerSessions", "reason");
    operation(router, "sessions", "revoke", "RevokeSession", "reason");
    operation(router, "screensets", "publish", "PublishScreenSet");
    operation(router, "policies", "activate", "ActivatePolicy");
    operation(router, "applications", "secret", "RotateSecret");
    operation(router, "users", "unlock", "UnlockUser");
    // children
    children(router, "customers", "identities", "Identities", "customerId", "createdAt");
    children(router, "customers", "sessions", "Sessions", "customerId", "startedAt desc");
    children(router, "customers", "consents", "Consents", "customerId", "statementId");
    children(router, "customers", "events", "CustomerEvents", "customerId", "createdAt desc");
    children(router, "providers", "identities", "Identities", "providerId", "createdAt");
    children(router, "statements", "consents", "Consents", "statementId", "createdAt");
    // CRUD of every resource
    foreach (path, set; restResources)
      resource(router, path, set);
  }

  // ── building blocks ───────────────────────────────────────────────────────

  protected void resource(URLRouter router, string path, string set) {
    route(router, "GET", "/" ~ path, (ref ApiCall c) => page(engine.query(c.ctx, set, c.queryOptions)));
    route(router, "GET", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.read(c.ctx, set, c.param("id")));
    route(router, "POST", "/" ~ path, (ref ApiCall c) {
      c.status = 201;
      return engine.create(c.ctx, set, c.body);
    });
    route(router, "PUT", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.update(c.ctx, set, c.param("id"), c.body));
    route(router, "PATCH", "/" ~ path ~ "/:id", (ref ApiCall c) => engine.update(c.ctx, set, c.param("id"), c.body));
    route(router, "DELETE", "/" ~ path ~ "/:id", (ref ApiCall c) {
      engine.remove(c.ctx, set, c.param("id"));
      c.status = 204;
      return Json(null);
    });
  }

  /// POST /<path>/{id}/<verb> → action(id, picked body members)
  protected void operation(URLRouter router, string path, string verb, string action, string[] members...) {
    operation(router, path, verb, action, 200, members);
  }

  /// POST /<path>/{id}/<verb> → action(id, picked body members), answering with status.
  protected void operation(URLRouter router, string path, string verb, string action, int status, string[] members...) {
    auto names = members.dup;
    route(router, "POST", "/" ~ path ~ "/:id/" ~ verb, (ref ApiCall c) {
      auto p = pick(c.body, names);
      p["id"] = c.param("id");
      c.status = status;
      return engine.invoke(c.ctx, action, p);
    });
  }

  /// POST /customers/{id}/consents/<verb> {statementId, note}
  protected void consentDecision(URLRouter router, string verb, string action) {
    route(router, "POST", "/customers/:id/consents/" ~ verb, (ref ApiCall c) {
      auto p = pick(c.body, "statementId", "note");
      p["customerId"] = c.param("id");
      return engine.invoke(c.ctx, action, p);
    });
  }

  /// POST /flows/<path> → action(picked body members, the client of the request).
  protected void flow(URLRouter router, string path, string action, int status, string[] members...) {
    auto withClient = engine.model.findAction(action).parameters.any!(d => d.name == "ipAddress");
    auto names = members.dup ~ (withClient ? ["ipAddress", "userAgent", "device"] : []);
    route(router, "POST", "/flows/" ~ path, (ref ApiCall c) @trusted {
      auto p = pick(c.body, names);
      if (withClient && "ipAddress" !in p)
        p["ipAddress"] = c.header("X-Forwarded-For").length ? c.header("X-Forwarded-For").split(",")[0].strip
          : c.req.clientAddress.toAddressString;
      if (withClient && "userAgent" !in p)
        p["userAgent"] = c.header("User-Agent");
      if ("consents" in p && p["consents"].type == Json.Type.array)
        p["consents"] = textsOf(p, "consents").join(",");
      if ("claims" in p && p["claims"].type == Json.Type.object)
        p["claims"] = p["claims"].toString;
      if ("profileData" in p && p["profileData"].type == Json.Type.object)
        p["profileData"] = p["profileData"].toString;
      c.status = status;
      return engine.invoke(c.ctx, action, p);
    });
  }

  /// GET /<path>/{id}/<child> → the child set filtered by its reference.
  protected void children(URLRouter router, string path, string child, string set, string reference, string orderBy) {
    route(router, "GET", "/" ~ path ~ "/:id/" ~ child, (ref ApiCall c) {
      auto id = c.param("id");
      if (!isValidId(id))
        throw CidException.notFound("resource", id);
      engine.read(c.ctx, restResources[path], id); // 404 for unknown parents
      auto options = c.queryOptions;
      auto filter = reference ~ " eq '" ~ id ~ "'";
      options["$filter"] = "$filter" in options ? "(" ~ options["$filter"] ~ ") and " ~ filter : filter;
      if ("$orderby" !in options)
        options["$orderby"] = orderBy;
      return page(engine.query(c.ctx, set, options));
    });
  }

  /// The use case caller of a direct port call (like the engine: the token
  /// scopes with authentication, else a trusted caller).
  protected Caller caller(ref ApiCall c) {
    return callerOf(c.ctx, engine.enforceScopes);
  }

  protected static Json list(Json[] rows) {
    return Json(["count": Json(rows.length), "resources": Json(rows)]);
  }

  protected static Json page(ODataPage p) {
    return Json(["count": Json(p.total), "resources": Json(p.rows)]);
  }

  protected Json meta() {
    auto j = Json.emptyObject;
    j["service"] = "uim-customer-identity";
    j["version"] = serviceVersion;
    j["security"] = security.mode;
    j["language"] = currentLanguage;
    j["resources"] = texts(restResources.keys.sort.array);
    j["customerStatuses"] = texts(domainEnumValues!CustomerStatus);
    j["providerTypes"] = texts(domainEnumValues!IdentityProviderType);
    j["consentTypes"] = texts(domainEnumValues!ConsentType);
    j["customerActions"] = texts(domainEnumValues!CustomerAction);
    j["scopes"] = texts(knownScopes);
    j["kpis"] = texts(statisticNames);
    return j;
  }

  /// The listed members of a body (unknown ones would be refused by the engine).
  protected static Json pick(Json body, string[] names...) {
    auto j = Json.emptyObject;
    foreach (n; names)
      if (n in body && body[n].type != Json.Type.null_)
        j[n] = body[n];
    return j;
  }

  // ── routing ───────────────────────────────────────────────────────────────
  protected void route(URLRouter router, string method, string path, Json delegate(ref ApiCall) @safe action) {
    auto full = root ~ path;
    auto withBody = method == "POST" || method == "PUT" || method == "PATCH";
    auto handler = (HTTPServerRequest req, HTTPServerResponse res) @safe { serve(req, res, withBody, action); };
    switch (method) {
    case "GET":
      router.get(full, handler);
      break;
    case "POST":
      router.post(full, handler);
      break;
    case "PUT":
      router.put(full, handler);
      break;
    case "PATCH":
      router.patch(full, handler);
      break;
    case "DELETE":
      router.delete_(full, handler);
      break;
    default:
      assert(false, method);
    }
  }

  protected void serve(HTTPServerRequest req, HTTPServerResponse res, bool withBody,
    scope Json delegate(ref ApiCall) @safe action) @trusted {
    Json body;
    int status;
    auto requestId = randomUUID.toString;
    auto target = req.requestPath.toString;
    try {
      ApiCall c;
      c.req = req;
      c.res = res;
      c.ctx = security.resolve(req, "rest");
      if (security.requireAuthentication && !c.ctx.authenticated) {
        status = 401;
        body = errorBody("401", localizedMessage(new Exception("A valid bearer token is required")), requestId, target);
      } else {
        if (withBody) {
          string text;
          try
            text = req.bodyReader.readAllUTF8(false, maxBody);
          catch (Exception e)
            throw new EntitySetException(413, "PayloadTooLarge", "The request body exceeds " ~ maxBody.to!string ~ " bytes");
          c.body = parseBody(text);
        } else
          c.body = Json.emptyObject;
        body = action(c);
        status = c.status;
      }
    } catch (EntitySetException e) {
      status = e.status;
      body = errorBody(e.status.to!string, localizedMessage(e), requestId, target);
    } catch (CustomerIdentityException e) {
      status = statusOf(e.kind);
      body = errorBody(status.to!string, localizedMessage(e), requestId, target);
    } catch (Exception e) {
      status = 500;
      body = errorBody("500", localizedMessage(new Exception("Internal error")), requestId, target);
      logServiceEvent("error", "unhandled REST error", Json([
          "path": Json(target), "error": Json(e.msg), "requestId": Json(requestId)
        ]));
    }
    res.headers["Cache-Control"] = "no-store";
    if (status == 204 || status == 304) {
      res.statusCode = status;
      res.writeVoidBody();
    } else
      res.writeJsonBody(body, status);
  }

  static Json parseBody(string text) @trusted {
    if (text.strip.length == 0)
      return Json.emptyObject;
    Json j;
    try
      j = parseJsonString(text);
    catch (Exception e)
      throw CidException.invalid("error.requestJson");
    if (!j.isObject)
      throw CidException.invalid("error.requestObject");
    return j;
  }

  static Json errorBody(string code, string message, string requestId, string target) {
    auto e = Json.emptyObject;
    e["code"] = code;
    e["message"] = message;
    e["requestId"] = requestId;
    e["target"] = target;
    return Json(["error": e]);
  }
}
