/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintenance of destinations, fragments and certificates (read: Read,
/// write: Manage):
///
///   destinations  unique names per level and service instance; references
///                 to fragments and certificates (keystore / truststore) are
///                 checked; secrets are sealed, write-only and dropped when
///                 the authentication no longer needs them; the connection
///                 check stores its result with the destination
///   fragments     unique names; used fragments cannot be deleted
///   certificates  unique names; PEM and DER are read on upload (subject,
///                 issuer, serial number, validity, fingerprint); content
///                 and password are sealed; used ones cannot be deleted
///
/// Quotas of the tenant's plan limit the number of each.
module uim.platform.destination.application.usecases.destinations;

import std.digest.sha : sha256Of;
import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// "AB:CD:…" of bytes.
private string colonHex(const(ubyte)[] bytes) {
  import std.format : format;

  return bytes.map!(b => format("%02X", b)).join(":");
}

class ManageDestinationsUseCase : ResourceInteractor!(Destination, DestinationId, DestinationInput), IManageDestinations {
  protected ISecretCipher cipher;
  protected TokenBroker tokens;
  protected IHttpGateway http;

  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy,
    ISecretCipher cipher, TokenBroker tokens, IHttpGateway http) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
    this.tokens = tokens;
    this.http = http !is null ? http : new OfflineHttpGateway;
  }

  protected override IDstRepository!(Destination, DestinationId) store() {
    return repos.destinations;
  }

  protected override string term() {
    return "destination";
  }

  protected override string eventPrefix() {
    return "destination";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// Secrets are write-only: "" in the input keeps the stored value.
  protected override DestinationInput toInput(const Destination e) {
    return DestinationInput(e.name, e.description, cast(string) e.destinationType, e.url, cast(string) e.proxyType,
      e.locationId, cast(string) e.authentication, e.user, "", e.clientId, "", e.tokenServiceUrl, e.tokenServiceUser,
      "", e.keyStoreId.value, e.trustStoreId.value, cast(string) e.level, e.serviceInstance, e.fragments.dup,
      e.properties.dup, cast(string) e.status);
  }

  protected override void fromInput(TenantId t, ref Destination e, DestinationInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.destinationType = parseDomainEnumOr!DestinationType(i.destinationType, DestinationType.http, "destinationType");
    e.url = i.url.strip;
    e.proxyType = parseDomainEnumOr!ProxyType(i.proxyType, ProxyType.internet, "proxyType");
    e.locationId = i.locationId.strip;
    e.authentication = parseDomainEnumOr!AuthenticationType(i.authentication, AuthenticationType.noAuthentication,
      "authentication");
    e.user = i.user.strip;
    e.clientId = i.clientId.strip;
    e.tokenServiceUrl = i.tokenServiceUrl.strip;
    e.tokenServiceUser = i.tokenServiceUser.strip;
    if (i.password.length)
      e.password = cipher.seal(i.password);
    if (i.clientSecret.length)
      e.clientSecret = cipher.seal(i.clientSecret);
    if (i.tokenServicePassword.length)
      e.tokenServicePassword = cipher.seal(i.tokenServicePassword);
    dropUnusedSecrets(e);
    e.keyStoreId = certificateRef(t, i.keyStoreId, CertificateKind.keystore);
    e.trustStoreId = certificateRef(t, i.trustStoreId, CertificateKind.truststore);
    e.level = parseDomainEnumOr!DestinationLevel(i.level, DestinationLevel.subaccount, "level");
    e.serviceInstance = i.serviceInstance.strip;
    string[] fragments;
    foreach (f; cleanList(i.fragments))
      fragments ~= fragmentOf(t, f).id.value;
    e.fragments = fragments;
    e.properties = normalizeProperties(i.properties);
    e.status = parseDomainEnumOr!DestinationStatus(i.status, DestinationStatus.active, "status");
  }

  /// Secrets the authentication does not use are removed (no stale credentials).
  protected static void dropUnusedSecrets(ref Destination e) {
    auto a = e.authentication;
    if (a != AuthenticationType.basicAuthentication && a != AuthenticationType.oAuth2Password)
      e.password = "";
    if (!isOAuth2(a)) {
      e.clientSecret = "";
      e.tokenServicePassword = "";
    }
  }

  protected override void beforeSave(TenantId t, ref Destination e, bool creating, const string[] changed,
    const Caller caller) {
    import std.uni : icmp;

    foreach (o; repos.destinations.findAll(t))
      if (o.id != e.id && o.level == e.level && o.nameScope == e.nameScope && icmp(o.name, e.name) == 0)
        throw DstException.conflict("rule.destinationNameExists", e.name, e.nameScope.length ? " (" ~ e.nameScope ~ ")" : "");
    if (creating) {
      auto limit = tenantQuotaOf(t).destinations;
      if (TenantQuota.exceeded(limit, repos.destinations.countAll(t)))
        throw DstException.ruleViolation("rule.quotaDestinations", t.value, limit.to!string);
    } else if (changed.length) {
      // a changed configuration invalidates the last check and cached tokens
      e.checkStatus = ConnectionStatus.unchecked;
      e.checkMessage = "";
      tokens.forget(t.value ~ "|" ~ e.id.value ~ "|");
    }
  }

  protected override Json beforeRemove(TenantId t, const Destination e, const Caller caller) {
    tokens.forget(t.value ~ "|" ~ e.id.value ~ "|");
    return Json(["name": Json(e.name)]);
  }

  override Destination get(TenantId t, DestinationId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Destination[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  Destination checkConnection(TenantId t, DestinationId id, const Caller caller) {
    auto d = get(t, id, caller);
    caller.require(manageScope);
    runCheck(t, d, caller.user);
    return d;
  }

  /// Check and store the result without scope checks (housekeeping).
  void runCheck(TenantId t, ref Destination d, UserId actor) {
    auto r = probe(t, d);
    d.checkStatus = r.status;
    d.checkMessage = r.message;
    d.checkedAt = now;
    repos.destinations.save(d);
    emit(r.status == ConnectionStatus.failed ? "check.failed" : "check.done", t, actor, d.id.value, Json([
        "status": Json(cast(string) r.status), "message": Json(decodeMessage("en", r.message))
      ]));
  }

  private struct CheckOutcome {
    ConnectionStatus status;
    string message; /// encoded (encodeMessage)
  }

  protected CheckOutcome probe(TenantId t, const Destination stored) {
    auto problems = configurationProblems(stored);
    if (problems.length)
      return CheckOutcome(ConnectionStatus.failed, encodeMessage("check.incomplete",
          renderMessage("en", problems[0].key, problems[0].args)));
    if (stored.destinationType != DestinationType.http)
      return CheckOutcome(ConnectionStatus.warning, encodeMessage("check.notHttp", cast(string) stored.destinationType));
    if (stored.proxyType == ProxyType.onPremise)
      return CheckOutcome(ConnectionStatus.warning, encodeMessage("check.onPremise", stored.locationId.length
          ? stored.locationId : "-"));
    if (!policy.allowOutbound)
      return CheckOutcome(ConnectionStatus.warning, encodeMessage("check.offline"));
    auto d = openSecrets(stored);
    HttpExchange x;
    x.method = "GET";
    x.url = withQueries(d.url, urlExtras(d.properties, "queries"));
    x.timeoutMs = policy.connectionTimeoutMs;
    foreach (k, v; urlExtras(d.properties, "headers"))
      x.headers[k] = v;
    if (!needsUserToken(d.authentication))
      foreach (token; tokens.tokensFor(d, "", t.value ~ "|" ~ d.id.value ~ "|check")) {
        if (token.error.length)
          return CheckOutcome(ConnectionStatus.failed, encodeMessage("check.token", token.error));
        if (token.httpHeaderKey.length)
          x.headers[token.httpHeaderKey] = token.httpHeaderValue;
      }
    auto o = http.send(x);
    if (!o.reached)
      return CheckOutcome(ConnectionStatus.failed, encodeMessage("check.unreachable", o.error));
    if (o.status >= 500)
      return CheckOutcome(ConnectionStatus.failed, encodeMessage("check.serverError", o.status.to!string));
    if (o.status >= 400)
      return CheckOutcome(ConnectionStatus.warning, encodeMessage("check.refused", o.status.to!string));
    return CheckOutcome(ConnectionStatus.ok, encodeMessage("check.ok", o.status.to!string, o.durationMs.to!string));
  }

  /// A copy with opened secrets (lookups, checks).
  Destination openSecrets(const Destination stored) @trusted {
    auto d = cast(Destination) stored;
    d.properties = stored.properties.dup;
    d.fragments = stored.fragments.dup;
    d.password = cipher.open(stored.password);
    d.clientSecret = cipher.open(stored.clientSecret);
    d.tokenServicePassword = cipher.open(stored.tokenServicePassword);
    return d;
  }
}

/// The URL with additional query parameters (URL.queries.<name>).
string withQueries(string url, string[string] queries) @trusted {
  import std.uri : encodeComponent;

  if (queries.length == 0)
    return url;
  auto q = queries.keys.sort.map!(k => encodeComponent(k) ~ "=" ~ encodeComponent(queries[k])).join("&");
  return url ~ (url.canFind('?') ? "&" : "?") ~ q;
}

class ManageFragmentsUseCase : ResourceInteractor!(DestinationFragment, FragmentId, FragmentInput), IManageFragments {
  protected ISecretCipher cipher;
  protected TokenBroker tokens;

  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy,
    ISecretCipher cipher, TokenBroker tokens) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
    this.tokens = tokens;
  }

  protected override IDstRepository!(DestinationFragment, FragmentId) store() {
    return repos.fragments;
  }

  protected override string term() {
    return "fragment";
  }

  protected override string eventPrefix() {
    return "fragment";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override FragmentInput toInput(const DestinationFragment e) {
    return FragmentInput(e.name, e.description, e.url, e.proxyType, e.locationId, e.authentication, e.user, "",
      e.clientId, "", e.tokenServiceUrl, e.tokenServiceUser, "", e.keyStoreId.value, e.trustStoreId.value,
      e.properties.dup);
  }

  protected override void fromInput(TenantId t, ref DestinationFragment e, FragmentInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.url = i.url.strip;
    e.proxyType = i.proxyType.strip.length ? cast(string) parseDomainEnum!ProxyType(i.proxyType, "proxyType") : "";
    e.locationId = i.locationId.strip;
    e.authentication = i.authentication.strip.length
      ? cast(string) parseDomainEnum!AuthenticationType(i.authentication, "authentication") : "";
    e.user = i.user.strip;
    e.clientId = i.clientId.strip;
    e.tokenServiceUrl = i.tokenServiceUrl.strip;
    e.tokenServiceUser = i.tokenServiceUser.strip;
    if (i.password.length)
      e.password = cipher.seal(i.password);
    if (i.clientSecret.length)
      e.clientSecret = cipher.seal(i.clientSecret);
    if (i.tokenServicePassword.length)
      e.tokenServicePassword = cipher.seal(i.tokenServicePassword);
    e.keyStoreId = certificateRef(t, i.keyStoreId, CertificateKind.keystore);
    e.trustStoreId = certificateRef(t, i.trustStoreId, CertificateKind.truststore);
    e.properties = normalizeProperties(i.properties);
  }

  protected override void beforeSave(TenantId t, ref DestinationFragment e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.fragments.findAll(t), e, "fragment");
    if (creating) {
      auto limit = tenantQuotaOf(t).fragments;
      if (TenantQuota.exceeded(limit, repos.fragments.countAll(t)))
        throw DstException.ruleViolation("rule.quotaFragments", t.value, limit.to!string);
    } else if (changed.length)
      tokens.forget(t.value ~ "|");
  }

  protected override Json beforeRemove(TenantId t, const DestinationFragment e, const Caller caller) {
    auto users = repos.destinations.findAll(t).count!(d => d.fragments.canFind(e.id.value));
    if (users > 0)
      throw DstException.ruleViolation("rule.fragmentInUse", e.name, users.to!string);
    return Json(["name": Json(e.name)]);
  }

  override DestinationFragment get(TenantId t, FragmentId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override DestinationFragment[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

class ManageCertificatesUseCase : ResourceInteractor!(Certificate, CertificateId, CertificateInput), IManageCertificates {
  protected ISecretCipher cipher;

  this(DstRepositories repos, IClock clock, IAuditTrail audit, IDstUnitOfWork unitOfWork, DstPolicy policy,
    ISecretCipher cipher) {
    super(repos, clock, audit, unitOfWork, policy);
    this.cipher = cipher;
  }

  protected override IDstRepository!(Certificate, CertificateId) store() {
    return repos.certificates;
  }

  protected override string term() {
    return "certificate";
  }

  protected override string eventPrefix() {
    return "certificate";
  }

  protected override string writeScope() {
    return manageScope;
  }

  /// The kind decides where the certificate may be referenced.
  protected override string[] immutableAttributes() {
    return ["kind"];
  }

  /// Content and password are write-only ("" keeps them).
  protected override CertificateInput toInput(const Certificate e) {
    return CertificateInput(e.name, e.description, cast(string) e.kind, cast(string) e.format_, "", "", e.subject,
      e.issuer, e.serialNumber, validityText(e.validFrom), validityText(e.validTo, true));
  }

  protected override void fromInput(TenantId t, ref Certificate e, CertificateInput i, bool creating,
    const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.kind = parseDomainEnumOr!CertificateKind(i.kind, CertificateKind.keystore, "kind");
    e.format_ = parseDomainEnumOr!CertificateFormat(i.format_, CertificateFormat.pem, "format");
    if (i.password.length)
      e.password = cipher.seal(i.password);
    auto content = i.content.strip.length ? i.content.strip : (e.content.length ? cipher.open(e.content) : "");
    e.subject = i.subject.strip;
    e.issuer = i.issuer.strip;
    e.serialNumber = i.serialNumber.strip;
    e.validFrom = validityTime(i.validFrom, "validFrom");
    e.validTo = validityTime(i.validTo, "validTo", true);
    e.fingerprint = "";
    if (content.length == 0)
      return; // validate() reports the missing content
    if (content.length > maxCertificateBytes)
      throw DstException.invalid("error.tooLong", "@field.content", maxCertificateBytes.to!string);
    auto x = readCertificate(content, e.format_);
    if (e.format_ == CertificateFormat.pem || e.format_ == CertificateFormat.der) {
      // the certificate itself is the source of truth
      e.subject = x.subject;
      e.issuer = x.issuer;
      e.serialNumber = x.serialNumber;
      e.validFrom = x.validFrom;
      e.validTo = x.validTo;
      e.fingerprint = x.fingerprint;
    } else
      e.fingerprint = colonHex(sha256Of(decodeBase64(content)));
    if (i.content.strip.length)
      e.content = cipher.seal(content);
  }

  protected override void beforeSave(TenantId t, ref Certificate e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.certificates.findAll(t), e, "certificate");
    if (creating) {
      auto limit = tenantQuotaOf(t).certificates;
      if (TenantQuota.exceeded(limit, repos.certificates.countAll(t)))
        throw DstException.ruleViolation("rule.quotaCertificates", t.value, limit.to!string);
    }
  }

  protected override Json beforeRemove(TenantId t, const Certificate e, const Caller caller) {
    auto users = usageOf(t, e.id);
    if (users > 0)
      throw DstException.ruleViolation("rule.certificateInUse", e.name, users.to!string);
    return Json(["name": Json(e.name)]);
  }

  /// Destinations and fragments referencing the certificate.
  size_t usageOf(TenantId t, CertificateId id) {
    return repos.destinations.findAll(t).count!(d => d.keyStoreId == id || d.trustStoreId == id)
      + repos.fragments.findAll(t).count!(f => f.keyStoreId == id || f.trustStoreId == id);
  }

  override Certificate get(TenantId t, CertificateId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Certificate[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }
}

///
unittest {
  assert(withQueries("https://x/a", ["sap-client": "100"]) == "https://x/a?sap-client=100");
  assert(withQueries("https://x/a?b=1", ["c": "a b"]) == "https://x/a?b=1&c=a%20b");
  assert(colonHex([0xab, 0x01]) == "AB:01");
}
