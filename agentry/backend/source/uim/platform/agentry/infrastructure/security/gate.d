/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The single entry to all APIs: authenticates the caller, checks the tenant
/// and — for REST — the scope of the resource, and writes the audit log.
module uim.platform.agentry.infrastructure.security.gate;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

///
///   jwt    built-in login (default): session tokens issued by /auth/login
///   xsuaa  SAP BTP: RS256 tokens of the bound XSUAA instance, forwarded by the approuter
///   open   no authentication, tenant / user from X-Tenant-Id / X-User-Id (local development only)
///
/// The gate overwrites X-Tenant-Id and X-User-Id with the verified values, so
/// the controllers behind it can rely on these headers.
import vibe.http.common : HTTPMethod;
import vibe.http.server : HTTPServerRequest, HTTPServerRequestDelegate, HTTPServerRequestHandler, HTTPServerResponse;
import vibe.textfilter.urlencode : urlDecode;

class SecurityGate {
  protected AgentryConfig config;
  protected SessionTokens tokens; /// jwt mode
  protected ITokenVerifier xsuaa; /// xsuaa mode
  protected IAccess access;
  protected ITenantDirectory tenants;
  protected IAuditTrail audit;

  this(AgentryConfig config, SessionTokens tokens, IAccess access, ITenantDirectory tenants, IAuditTrail audit) {
    this.config = config;
    this.tokens = tokens;
    this.access = access;
    this.tenants = tenants;
    this.audit = audit;
    if (config.authMode == "xsuaa") {
      auto verifier = (() @trusted => new Rs256TokenVerifier(config.xsuaaVerificationKey))();
      verifier.expectedAudience = config.xsuaaAppName;
      xsuaa = verifier;
    }
  }

  /// Protect a handler.
  HTTPServerRequestDelegate protect(HTTPServerRequestHandler inner) {
    return (HTTPServerRequest req, HTTPServerResponse res) @safe {
      RequestIdentity identity;
      string code, message;
      if (!authenticate(req, identity, code, message)) {
        res.headers["WWW-Authenticate"] = "Bearer";
        return writeErrorBody(res, 401, code, message);
      }
      if (!tenants.isActive(identity.tenantId))
        return writeErrorBody(res, 403, "TenantSuspended", "The tenant is suspended");

      auto path = req.requestPath.toString;
      if (!identity.user.isNull && identity.user.mustChangePassword && !path.startsWith("/auth/"))
        return writeErrorBody(res, 403, "PasswordChangeRequired", "Change the initial password first");

      auto isRead = req.method == HTTPMethod.GET || req.method == HTTPMethod.HEAD;
      auto resource = restResource(path);
      if (resource.length) {
        auto access = accessTo(resource);
        auto needed = isRead ? access.read : req.method == HTTPMethod.DELETE ? access.remove : access.write;
        if (!identity.has(needed))
          return writeErrorBody(res, 403, "Forbidden", "The scope " ~ needed ~ " is required");
      }

      req.headers.removeAll("X-Tenant-Id");
      req.headers.removeAll("X-User-Id");
      req.headers["X-Tenant-Id"] = identity.tenantId.idText;
      req.headers["X-User-Id"] = identity.userId.idText;
      attachIdentity(req, identity);
      res.headers["Cache-Control"] = "no-store";
      inner.handleRequest(req, res);
      if (!isRead && res.headerWritten && res.statusCode < 400)
        recordChange(req, res, identity, path);
    };
  }

  /// Identify the caller; false with an error code if this fails. fallbackToken is
  /// used without an Authorization header: only the web console passes one (its
  /// cookie), because only the console checks a CSRF token with every change.
  bool authenticate(HTTPServerRequest req, out RequestIdentity identity, out string code, out string message,
    string fallbackToken = "") {
    if (config.authMode == "open") {
      identity.tenantId = tenantIdOf(req.headers.get("X-Tenant-Id", config.defaultTenant));
      if (identity.tenantId.isNull)
        identity.tenantId = tenantIdOf(config.defaultTenant);
      identity.userId = userIdOf(req.headers.get("X-User-Id", "anonymous"));
      identity.scopes = knownScopes.dup;
      return true;
    }

    code = "Unauthorized";
    message = "Log in first";
    auto header = req.headers.get("Authorization", "");
    auto token = header.length >= 8 && header[0 .. 7].toLower == "bearer " ? header[7 .. $].strip : fallbackToken;
    if (token.length == 0)
      return false;

    if (config.authMode == "xsuaa") {
      Json claims;
      if (!xsuaa.verify(token, claims))
        return false;
      identity.tenantId = tenantIdOf(claims.fieldString("zid"));
      identity.userId = userIdOf(claims.fieldString("user_name", claims.fieldString("client_id")));
      identity.scopes = scopesOfXsuaa(claims.fieldStrings("scope"), config.xsuaaAppName);
      return !identity.tenantId.isNull && !identity.userId.isNull;
    }

    if (!tokens.read(token, identity.claims))
      return false;
    auto session = access.resume(identity.claims);
    if (!session.success) {
      code = session.errorCode;
      message = session.message;
      return false;
    }
    identity.user = session.user;
    identity.tenantId = session.user.tenantId;
    identity.userId = UserId(session.user.id.value);
    identity.scopes = session.scopes;
    return true;
  }

  /// First path segment below a REST root, "" for other paths.
  protected string restResource(string path) {
    foreach (root; [config.apiPath, config.restPath]) {
      auto prefix = root.stripRight("/") ~ "/";
      if (path.startsWith(prefix)) {
        auto rest = path[prefix.length .. $].split("/");
        return rest.length && rest[0].length ? rest[0] : "unknown";
      }
    }
    return "";
  }

  protected void recordChange(HTTPServerRequest req, HTTPServerResponse res, RequestIdentity identity, string path) {
    if (path.startsWith("/auth/") || path.canFind("/notifications"))
      return; // logged by the use case / private read state
    try {
      auto subject = urlDecode(path);
      foreach (root; [config.apiPath, config.restPath, config.odataPath])
        if (subject.startsWith(root))
          subject = subject[root.length .. $].stripLeft("/");
      if (auto location = "Location" in res.headers)
        subject = (*location)[(*location).lastIndexOf('/') + 1 .. $];
      else if (req.method == HTTPMethod.POST && req.json.type == Json.Type.object && req.json.fieldString("id").length)
        subject ~= " " ~ req.json.fieldString("id");
      audit.record(identity.tenantId, identity.userId.idText, req.method.to!string, subject);
    } catch (Exception e)
      logWarn("agentry: cannot write the audit log: %s", e.msg);
  }
}

/// XSUAA scopes ("<xsappname>.AgentryViewer") → scopes of the service.
string[] scopesOfXsuaa(const string[] granted, string appName) {
  bool has(string name) {
    return granted.canFind(appName ~ "." ~ name);
  }

  string[] scopes;
  if (has("AgentryAdmin"))
    scopes = knownScopes.dup;
  else if (has("AgentryOperator"))
    scopes = [readScope, operateScope];
  else if (has("AgentryViewer"))
    scopes = [readScope];
  if (has("Callback"))
    scopes ~= callbackScope;
  return scopes;
}

/// Granted to the SaaS registry of SAP BTP only.
enum string callbackScope = "Callback";

/// Uniform error body of all adapters.
void writeErrorBody(HTTPServerResponse res, int status, string code, string message) {
  res.headers["Cache-Control"] = "no-store";
  res.headers["OData-Version"] = "4.0";
  res.writeBody(Json.emptyObject.set("error", Json.emptyObject.set("code", code).set("message", message)).toString,
    status, "application/json");
}

///
unittest {
  mixin(ShowTest!("scopesOfXsuaa"));

  assert(scopesOfXsuaa(["app!t1.AgentryViewer", "openid"], "app!t1") == [readScope]);
  assert(scopesOfXsuaa(["app!t1.AgentryAdmin"], "app!t1") == knownScopes);
  assert(scopesOfXsuaa(["other!t1.AgentryAdmin"], "app!t1") == []);
}
