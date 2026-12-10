/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Request and result of a lookup — what a consuming application gets, in
/// the shape of the SAP BTP Destination service ("Find a destination").
module uim.platform.destination.application.dtos.lookup;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct LookupRequest {
  TenantId tenantId;
  Caller caller;
  string name; /// destination name (case sensitive)
  string serviceInstance; /// prefer the destination of this instance
  string fragment; /// name of a fragment to merge in last ("X-fragment-name")
  string userToken; /// JWT of the business user ("X-user-token"; user flows)
}

/// An auth token of a lookup; error is set instead of value if the flow
/// could not produce one (as in SAP BTP the lookup still succeeds).
struct AuthToken {
  string type; /// "Basic", "Bearer", …
  string value;
  string httpHeaderKey; /// "Authorization", "SAP-Connectivity-Authentication"
  string httpHeaderValue;
  long expiresIn; /// seconds (0 = unknown)
  string error;
}

/// A certificate of the destination (keystore or truststore) with its content.
struct LookupCertificate {
  string name;
  string kind; /// keystore | truststore
  string format; /// pem | der | p12 | pfx | jks
  string content; /// PEM text or base64
  string password; /// keystore password ("" if none)
}

struct LookupResult {
  string owner; /// "subaccount" or the service instance of the destination
  string subaccount; /// the tenant of the destination (SubaccountId of a subaccount level one)
  string destinationId;
  string[] fragments; /// names of the merged fragments, in their order
  ConfigurationEntry[] configuration; /// flat SAP BTP configuration incl. secrets
  AuthToken[] authTokens;
  LookupCertificate[] certificates;

  /// The SAP BTP JSON form: owner, destinationConfiguration, authTokens,
  /// certificates.
  Json toJson() const @trusted {
    auto j = Json.emptyObject;
    auto instance = owner != "subaccount";
    j["owner"] = Json(["SubaccountId": instance || !subaccount.length ? Json(null) : Json(subaccount),
        "InstanceId": instance ? Json(owner) : Json(null)]);
    auto c = Json.emptyObject;
    foreach (e; configuration)
      c[e.key] = e.value;
    j["destinationConfiguration"] = c;
    auto tokens = Json.emptyArray;
    foreach (t; authTokens) {
      auto o = Json.emptyObject;
      o["type"] = t.type;
      o["value"] = t.value;
      if (t.httpHeaderKey.length)
        o["http_header"] = Json(["key": Json(t.httpHeaderKey), "value": Json(t.httpHeaderValue)]);
      if (t.expiresIn > 0)
        o["expires_in"] = t.expiresIn.to!string;
      if (t.error.length)
        o["error"] = t.error;
      tokens ~= o;
    }
    j["authTokens"] = tokens;
    auto certs = Json.emptyArray;
    foreach (x; certificates) {
      auto o = Json(["Name": Json(x.name), "Type": Json(x.format.toUpper == "PEM" ? "CERTIFICATE" : x.format.toUpper),
          "Content": Json(x.content), "Kind": Json(x.kind)]);
      if (x.password.length)
        o["Password"] = x.password;
      certs ~= o;
    }
    j["certificates"] = certs;
    auto f = Json.emptyArray;
    foreach (n; fragments)
      f ~= Json(n);
    j["fragments"] = f;
    return j;
  }
}

///
unittest {
  LookupResult r;
  r.owner = "subaccount";
  r.configuration = [ConfigurationEntry("Name", "ERP"), ConfigurationEntry("URL", "https://erp")];
  r.authTokens = [AuthToken("Basic", "dTpw", "Authorization", "Basic dTpw")];
  r.certificates = [LookupCertificate("erp.pem", "truststore", "pem", "-----BEGIN…")];
  auto j = r.toJson();
  assert(j["destinationConfiguration"]["URL"].get!string == "https://erp");
  assert(j["authTokens"][0]["http_header"]["value"].get!string == "Basic dTpw");
  assert(j["owner"]["InstanceId"].type == Json.Type.null_ && j["certificates"][0]["Type"].get!string == "CERTIFICATE");
}
