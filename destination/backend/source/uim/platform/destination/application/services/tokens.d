/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The auth tokens of a destination (lookup, connection check), as the
/// SAP BTP Destination service issues them:
///
///   BasicAuthentication             "Basic <base64(user:password)>"
///   OAuth2ClientCredentials         token service, grant client_credentials
///   OAuth2Password                  token service, grant password
///   OAuth2TechnicalUserPropagation  client_credentials; header
///                                   SAP-Connectivity-Technical-Authentication
///   OAuth2JWTBearer,                token service, grant jwt-bearer with the
///   OAuth2UserTokenExchange         user token of the caller
///   PrincipalPropagation            the user token, header
///                                   SAP-Connectivity-Authentication
///   SAML flows                      not supported (error token)
///   NoAuthentication, client cert.  no token
///
/// Tokens of the technical flows are cached (tokenCacheSeconds, at most
/// until they expire); a failing flow returns a token with an error, as in
/// SAP BTP the lookup itself succeeds. Error texts are English (the lookup
/// is a machine interface).
module uim.platform.destination.application.services.tokens;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// application/x-www-form-urlencoded
string formEncode(string[string] fields) @trusted {
  import std.uri : encodeComponent;

  return fields.keys.sort.map!(k => encodeComponent(k) ~ "=" ~ encodeComponent(fields[k])).join("&");
}

class TokenBroker {
  protected IHttpGateway http;
  protected IClock clock;
  protected DstPolicy policy;
  private struct Cached {
    AuthToken token;
    long until; /// std time
  }

  private Cached[string] cache;

  this(IHttpGateway http, IClock clock, DstPolicy policy) {
    this.http = http !is null ? http : new OfflineHttpGateway;
    this.clock = clock;
    this.policy = policy;
  }

  /// The tokens of a destination with opened secrets. cacheKey: "" = no cache.
  AuthToken[] tokensFor(const Destination d, string userToken, string cacheKey) {
    with (AuthenticationType) final switch (d.authentication) {
    case noAuthentication:
    case clientCertificateAuthentication:
      return null;
    case basicAuthentication:
      auto basic = basicAuthorization(d.user, d.password);
      return [AuthToken("Basic", basic["Basic ".length .. $], "Authorization", basic)];
    case oAuth2ClientCredentials:
      return [cached(cacheKey, () => request(d, ["grant_type": "client_credentials"], "Authorization"))];
    case oAuth2Password:
      return [cached(cacheKey, () => request(d, ["grant_type": "password", "username": d.user,
          "password": d.password], "Authorization"))];
    case oAuth2TechnicalUserPropagation:
      return [cached(cacheKey, () => request(d, ["grant_type": "client_credentials"],
          "SAP-Connectivity-Technical-Authentication"))];
    case oAuth2JwtBearer:
    case oAuth2UserTokenExchange:
      if (userToken.length == 0)
        return [errorToken("token.userTokenRequired", cast(string) d.authentication)];
      return [request(d, ["grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": userToken],
          "Authorization")];
    case principalPropagation:
      if (userToken.length == 0)
        return [errorToken("token.userTokenRequired", cast(string) d.authentication)];
      return [AuthToken("Bearer", userToken, "SAP-Connectivity-Authentication", "Bearer " ~ userToken)];
    case oAuth2SamlBearerAssertion:
    case samlAssertion:
      if (userToken.length == 0)
        return [errorToken("token.userTokenRequired", cast(string) d.authentication)];
      return [errorToken("token.unsupported", cast(string) d.authentication)];
    }
  }

  /// Forget the cached tokens of a destination (its configuration changed).
  void forget(string prefix) {
    foreach (k; cache.keys)
      if (k.startsWith(prefix))
        cache.remove(k);
  }

  protected AuthToken cached(string key, scope AuthToken delegate() @safe fetch) {
    auto at = clock.now;
    if (key.length)
      if (auto c = key in cache)
        if (c.until > at)
          return c.token;
    auto t = fetch();
    if (key.length && t.error.length == 0 && policy.tokenCacheSeconds > 0) {
      auto seconds = t.expiresIn > 0 ? min(policy.tokenCacheSeconds, max(0, t.expiresIn - 30)) : policy.tokenCacheSeconds;
      if (seconds > 0)
        cache[key] = Cached(t, plusSeconds(at, seconds));
    }
    return t;
  }

  /// POST to the token service; header: where the consumer puts the token.
  protected AuthToken request(const Destination d, string[string] form, string header) @trusted {
    if (!policy.allowOutbound)
      return errorToken("token.offline");
    HttpExchange x;
    x.method = "POST";
    x.url = d.tokenServiceUrl;
    x.timeoutMs = policy.connectionTimeoutMs;
    x.headers["Content-Type"] = "application/x-www-form-urlencoded";
    x.headers["Accept"] = "application/json";
    form["client_id"] = d.clientId;
    if (d.tokenServiceUser.length)
      x.headers["Authorization"] = basicAuthorization(d.tokenServiceUser, d.tokenServicePassword);
    else if (d.clientSecret.length)
      x.headers["Authorization"] = basicAuthorization(d.clientId, d.clientSecret);
    x.body = formEncode(form);
    auto o = http.send(x);
    if (!o.reached)
      return errorToken("token.unreachable", o.error);
    if (o.status < 200 || o.status >= 300)
      return errorToken("token.failed", o.status.to!string, o.body.length > 200 ? o.body[0 .. 200] : o.body);
    Json j;
    try
      j = parseJsonString(o.body);
    catch (Exception)
      return errorToken("token.invalid");
    if (!j.isObject || "access_token" !in j || j["access_token"].type != Json.Type.string)
      return errorToken("token.invalid");
    auto type = "token_type" in j && j["token_type"].type == Json.Type.string ? j["token_type"].get!string : "Bearer";
    if (type.toLower == "bearer")
      type = "Bearer";
    long expires;
    if ("expires_in" in j) {
      if (j["expires_in"].type == Json.Type.int_)
        expires = j["expires_in"].get!long;
      else if (j["expires_in"].type == Json.Type.string)
        try
          expires = j["expires_in"].get!string.to!long;
        catch (Exception) {
        }
    }
    auto value = j["access_token"].get!string;
    return AuthToken(type, value, header, type ~ " " ~ value, expires);
  }

  protected static AuthToken errorToken(string key, string[] args...) {
    AuthToken t;
    t.error = renderMessage("en", key, args);
    return t;
  }
}

/// A gateway answering from a script (tests, demo).
class ScriptedHttpGateway : IHttpGateway {
  HttpOutcome delegate(HttpExchange) @safe answer;
  HttpExchange[] sent;

  this(HttpOutcome delegate(HttpExchange) @safe answer) {
    this.answer = answer;
  }

  HttpOutcome send(HttpExchange x) {
    sent ~= x;
    return answer(x);
  }
}

///
unittest {
  import std.base64 : Base64;

  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto gw = new ScriptedHttpGateway((HttpExchange x) {
    if (x.url.canFind("down"))
      return HttpOutcome(false, 0, "", "connection refused");
    if (x.body.canFind("grant_type=password"))
      return HttpOutcome(true, 401, `{"error":"invalid_grant"}`);
    return HttpOutcome(true, 200, `{"access_token":"t0k","token_type":"bearer","expires_in":3600}`);
  });
  auto b = new TokenBroker(gw, clock, DstPolicy.init);
  Destination d;
  d.authentication = AuthenticationType.basicAuthentication;
  d.user = "u";
  d.password = "p";
  assert(b.tokensFor(d, "", "")[0].httpHeaderValue == "Basic dTpw");
  d.authentication = AuthenticationType.oAuth2ClientCredentials;
  d.clientId = "cid";
  d.clientSecret = "sec";
  d.tokenServiceUrl = "https://auth/oauth/token";
  auto t = b.tokensFor(d, "", "k1");
  assert(t[0].value == "t0k" && t[0].type == "Bearer" && t[0].httpHeaderValue == "Bearer t0k" && t[0].expiresIn == 3600);
  assert(gw.sent[0].headers["Authorization"] == "Basic " ~ Base64.encode(cast(const(ubyte)[]) "cid:sec"));
  assert(gw.sent[0].body.canFind("grant_type=client_credentials") && gw.sent[0].body.canFind("client_id=cid"));
  b.tokensFor(d, "", "k1");
  assert(gw.sent.length == 1, "cached");
  clock.advance(301);
  b.tokensFor(d, "", "k1");
  assert(gw.sent.length == 2, "cache expired");
  d.authentication = AuthenticationType.oAuth2Password;
  assert(b.tokensFor(d, "", "")[0].error.canFind("HTTP 401"));
  d.authentication = AuthenticationType.oAuth2JwtBearer;
  assert(b.tokensFor(d, "", "")[0].error.canFind("user token"));
  assert(b.tokensFor(d, "eyJ", "")[0].value == "t0k" && gw.sent[$ - 1].body.canFind("assertion=eyJ"));
  d.authentication = AuthenticationType.principalPropagation;
  assert(b.tokensFor(d, "eyJ", "")[0].httpHeaderKey == "SAP-Connectivity-Authentication");
  d.authentication = AuthenticationType.oAuth2ClientCredentials;
  d.tokenServiceUrl = "https://down/token";
  assert(b.tokensFor(d, "", "")[0].error.canFind("connection refused"));
  DstPolicy offline;
  offline.allowOutbound = false;
  assert(new TokenBroker(gw, clock, offline).tokensFor(d, "", "")[0].error.canFind("switched off"));
  assert(formEncode(["b": "x y", "a": "1&2"]) == "a=1%262&b=x%20y");
}
