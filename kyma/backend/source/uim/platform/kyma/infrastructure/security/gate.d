/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The single entry of all HTTP adapters: authenticates the caller and checks the
/// tenant. What a caller may do is decided by the adapters and use cases from the
/// scopes of the returned identity.
///
///   jwt    built-in login (default): session cookie or bearer token
///   xsuaa  SAP BTP: RS256 tokens of the bound XSUAA instance, forwarded by the approuter
///   open   no authentication, tenant and user from X-Tenant-Id / X-User-Id
///          (local development only)
module uim.platform.kyma.infrastructure.security.gate;

import vibe.http.common : Cookie, HTTPMethod;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

enum sessionCookie = "kyma_session";

class SecurityGate {
  protected KymaConfig config;
  protected KymaPorts ports;
  protected SessionTokens tokens; /// jwt mode
  protected ITokenVerifier xsuaa; /// xsuaa mode

  this(KymaConfig config, KymaPorts ports, SessionTokens tokens) {
    this.config = config;
    this.ports = ports;
    this.tokens = tokens;
    if (config.authMode == AuthMode.xsuaa) {
      auto verifier = (() @trusted => new Rs256TokenVerifier(config.xsuaaVerificationKey))();
      verifier.expectedAudience = config.xsuaaAppName;
      xsuaa = verifier;
    }
  }

  AuthMode mode() const {
    return config.authMode;
  }

  /// The caller of an API request; throws a KymaException (401, 403) if it is
  /// not authenticated, its tenant is suspended, the initial password was not
  /// changed yet or it may not even read.
  RequestIdentity identify(HTTPServerRequest req) {
    auto who = authenticate(req);
    if (who.account.mustChangePassword)
      throw new KymaForbiddenException("Change the initial password first").withCode("PasswordChangeRequired");
    who.require(viewerScope);
    return who;
  }

  /// Like identify, but without requiring permissions (own session, callbacks).
  RequestIdentity authenticate(HTTPServerRequest req) {
    final switch (config.authMode) {
    case AuthMode.open:
      return openIdentity(req);
    case AuthMode.xsuaa:
      return xsuaaIdentity(req);
    case AuthMode.jwt:
      return sessionIdentity(req);
    }
  }

  protected RequestIdentity openIdentity(HTTPServerRequest req) {
    auto tenant = req.headers.get("X-Tenant-Id", "").strip;
    auto user = req.headers.get("X-User-Id", "").strip;
    auto who = RequestIdentity.local(tenant.length ? tenant : config.defaultTenant, user.length ? user : "anonymous");
    validateAccessId("The tenant id", who.tenantId.value);
    ports.tenantDirectory.ensure(who.tenantId);
    requireActive(who.tenantId);
    if (!ports.tenantDirectory.isProvider(who.tenantId))
      who.scopes = who.scopes.filter!(s => s != tenantAdminScope).array;
    return who;
  }

  protected RequestIdentity xsuaaIdentity(HTTPServerRequest req) {
    Json claims;
    if (!xsuaa.verify(bearerToken(req), claims))
      throw loginRequired();
    RequestIdentity who;
    who.tenantId = idOf!TenantId(fieldString(claims, "zid"));
    who.userName = fieldString(claims, "user_name", fieldString(claims, "client_id"));
    who.userId = idOf!UserId(who.userName);
    if (who.tenantId.isNull || who.userId.isNull)
      throw loginRequired();
    auto directory = ports.tenantDirectory;
    who.scopes = scopesOfXsuaa(fieldStrings(claims, "scope"), config.xsuaaAppName, directory.isProvider(who.tenantId));
    if (who.has(callbackScope))
      return who;
    // XSUAA only issues scopes of this application to subscribed tenants
    if (who.scopes.length > 0)
      directory.ensure(who.tenantId, fieldString(member(claims, "ext_attr"), "zdn"));
    requireActive(who.tenantId);
    return who;
  }

  protected RequestIdentity sessionIdentity(HTTPServerRequest req) {
    auto token = bearerToken(req);
    if (token.length == 0) {
      token = req.cookies.get(sessionCookie, "");
      if (token.length > 0)
        requireSameOrigin(req);
    }
    SessionClaims claims;
    if (token.length == 0 || !tokens.read(token, claims))
      throw loginRequired();
    auto session = ports.authentication.resume(claims.tenantId, claims.userId, claims.securityStamp);
    RequestIdentity who;
    who.tenantId = session.user.tenantId;
    who.userId = UserId(session.user.id.value);
    who.userName = session.user.displayName;
    who.scopes = session.scopes;
    who.account = session.user;
    return who;
  }

  protected void requireActive(TenantId tenantId) {
    if (!ports.tenantDirectory.isActive(tenantId))
      throw new KymaForbiddenException("The tenant is suspended").withCode("TenantSuspended");
  }

  protected static string bearerToken(HTTPServerRequest req) {
    auto header = req.headers.get("Authorization", "").strip;
    return header.length > 7 && header[0 .. 7].toLower == "bearer " ? header[7 .. $].strip : "";
  }

  protected static KymaException loginRequired() {
    return new KymaUnauthorizedException("Log in first").withCode("LoginRequired");
  }

  // ── sessions ───────────────────────────────────────────────────────────

  /// Start (or renew) the browser session. Returns the token for API clients.
  string openSession(HTTPServerRequest req, HTTPServerResponse res, const UserAccount user) {
    auto token = tokens.issue(user);
    setSessionCookie(req, res, token, tokens.ttlSeconds);
    return token;
  }

  void closeSession(HTTPServerRequest req, HTTPServerResponse res) {
    setSessionCookie(req, res, "", 0);
  }

  protected static void setSessionCookie(HTTPServerRequest req, HTTPServerResponse res, string value, int seconds) {
    auto cookie = res.setCookie(sessionCookie, value, "/");
    cookie.httpOnly = true;
    cookie.sameSite = Cookie.SameSite.strict;
    if (seconds > 0)
      cookie.maxAge = seconds;
    else // delete it; vibe.d does not write a Max-Age of 0
      cookie.expires = "Thu, 01 Jan 1970 00:00:00 GMT";
    cookie.secure = req.tls || req.headers.get("X-Forwarded-Proto", "") == "https";
  }
}

/// CSRF protection of requests that rely on the cookie (in addition to
/// SameSite=Strict): changes must come from the own origin.
void requireSameOrigin(HTTPServerRequest req) {
  if (req.method == HTTPMethod.GET || req.method == HTTPMethod.HEAD)
    return;
  if (!isSameOrigin(req.headers.get("Sec-Fetch-Site", ""), req.headers.get("Origin", ""), req.headers.get("Host", "")))
    throw new KymaForbiddenException("Cross-site request refused").withCode("CrossSiteRequest");
}

bool isSameOrigin(string fetchSite, string origin, string host) {
  if (fetchSite.length > 0)
    return fetchSite == "same-origin" || fetchSite == "none";
  if (origin.length == 0)
    return true; // not a browser
  auto separator = origin.indexOf("://");
  return separator >= 0 && origin[separator + 3 .. $] == host;
}

///
unittest {
  mixin(ShowTest!("isSameOrigin"));

  assert(isSameOrigin("same-origin", "", "a"));
  assert(!isSameOrigin("cross-site", "http://a", "a") && !isSameOrigin("same-site", "", "a"));
  assert(isSameOrigin("", "http://a:8095", "a:8095") && !isSameOrigin("", "http://evil", "a") && !isSameOrigin("", "null", "a"));
  assert(isSameOrigin("", "", "a"));
}
