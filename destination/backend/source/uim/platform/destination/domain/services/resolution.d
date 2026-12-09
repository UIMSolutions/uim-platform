/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Resolution of a lookup, as in SAP BTP:
///
///   1. the destination: by name, the one of the service instance first,
///      then the one of the subaccount (tenant); inactive ones are not found
///   2. its fragments in their order, then the requested fragment — set
///      attributes of a fragment override the destination's
///   3. the flat configuration ("Name", "Type", "URL", "Authentication",
///      "ProxyType", "User", … plus the additional properties)
module uim.platform.destination.domain.services.resolution;

import std.base64 : Base64;
import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// The destination a lookup finds (Destination.init if none): names are
/// compared case sensitively (as in SAP BTP).
Destination selectDestination(const Destination[] candidates, string name, string serviceInstance) @trusted {
  Destination subaccount;
  foreach (d; candidates) {
    if (d.name != name || !d.isActive)
      continue;
    if (d.level == DestinationLevel.serviceInstance) {
      if (serviceInstance.length && d.serviceInstance == serviceInstance)
        return cast(Destination) d;
    } else if (subaccount.isNull)
      subaccount = cast(Destination) d;
  }
  return subaccount;
}

/// Merge a fragment: its set attributes override the destination's,
/// its properties are added (fragment values win).
Destination applyFragment(Destination d, const DestinationFragment f) @trusted {
  if (f.url.length)
    d.url = f.url;
  if (f.proxyType.length)
    d.proxyType = parseDomainEnum!ProxyType(f.proxyType, "proxyType");
  if (f.locationId.length)
    d.locationId = f.locationId;
  if (f.authentication.length)
    d.authentication = parseDomainEnum!AuthenticationType(f.authentication, "authentication");
  if (f.user.length)
    d.user = f.user;
  if (f.password.length)
    d.password = f.password;
  if (f.clientId.length)
    d.clientId = f.clientId;
  if (f.clientSecret.length)
    d.clientSecret = f.clientSecret;
  if (f.tokenServiceUrl.length)
    d.tokenServiceUrl = f.tokenServiceUrl;
  if (f.tokenServiceUser.length)
    d.tokenServiceUser = f.tokenServiceUser;
  if (f.tokenServicePassword.length)
    d.tokenServicePassword = f.tokenServicePassword;
  if (!f.keyStoreId.isNull)
    d.keyStoreId = f.keyStoreId;
  if (!f.trustStoreId.isNull)
    d.trustStoreId = f.trustStoreId;
  if (f.properties.length) {
    string[] merged = d.properties.dup;
    merged ~= f.properties;
    d.properties = normalizeProperties(merged);
  }
  return d;
}

/// One entry of a flat configuration (ordered).
struct ConfigurationEntry {
  string key;
  string value;
}

/// The flat configuration in SAP BTP names. Secrets are included as they
/// are in d (the caller opens or omits them); certificates by name.
ConfigurationEntry[] flatConfiguration(const Destination d, const string[string] certificateNames,
  bool withSecrets) @trusted {
  ConfigurationEntry[] entries;
  void add(string key, string value) {
    if (value.length)
      entries ~= ConfigurationEntry(key, value);
  }

  add("Name", d.name);
  add("Type", cast(string) d.destinationType);
  add("URL", d.url);
  add("Authentication", cast(string) d.authentication);
  add("ProxyType", cast(string) d.proxyType);
  add("CloudConnectorLocationId", d.locationId);
  add("Description", d.description);
  add("User", d.user);
  add("clientId", d.clientId);
  add("tokenServiceURL", d.tokenServiceUrl);
  add("tokenServiceUser", d.tokenServiceUser);
  if (withSecrets) {
    add("Password", d.password);
    add("clientSecret", d.clientSecret);
    add("tokenServicePassword", d.tokenServicePassword);
  }
  if (!d.keyStoreId.isNull)
    add("KeyStoreLocation", certificateNames.get(d.keyStoreId.value, d.keyStoreId.value));
  if (!d.trustStoreId.isNull)
    add("TrustStoreLocation", certificateNames.get(d.trustStoreId.value, d.trustStoreId.value));
  foreach (line; d.properties) {
    auto kv = splitProperty(line);
    if (kv !is null)
      add(kv[0], kv[1]);
  }
  return entries;
}

/// "Basic <base64(user:password)>"
string basicAuthorization(string user, string password) @trusted {
  return "Basic " ~ Base64.encode(cast(const(ubyte)[])(user ~ ":" ~ password)).idup;
}

/// Additional HTTP headers and query parameters of the properties
/// ("URL.headers.X-Api-Key=…", "URL.queries.sap-language=…").
string[string] urlExtras(const string[] properties, string kind) {
  string[string] m;
  auto prefix = "URL." ~ kind ~ ".";
  foreach (k, v; propertyMap(properties))
    if (k.startsWith(prefix) && k.length > prefix.length)
      m[k[prefix.length .. $]] = v;
  return m;
}

///
unittest {
  Destination a, b, c;
  a.name = "ERP";
  a.url = "https://sub";
  b.name = "ERP";
  b.level = DestinationLevel.serviceInstance;
  b.serviceInstance = "i1";
  b.url = "https://instance";
  c.name = "ERP";
  c.status = DestinationStatus.inactive;
  c.level = DestinationLevel.serviceInstance;
  c.serviceInstance = "i2";
  a.id = DestinationId("a");
  b.id = DestinationId("b");
  c.id = DestinationId("c");
  assert(selectDestination([a, b, c], "ERP", "i1").url == "https://instance");
  assert(selectDestination([a, b, c], "ERP", "i2").url == "https://sub", "inactive instance destination: subaccount");
  assert(selectDestination([a, b], "ERP", "").url == "https://sub");
  assert(selectDestination([a], "erp", "").isNull, "case sensitive");

  DestinationFragment f;
  f.url = "https://prod";
  f.authentication = "BasicAuthentication";
  f.user = "prod-user";
  f.properties = ["sap-client=300"];
  a.properties = ["sap-client=100", "x=1"];
  auto r = applyFragment(a, f);
  assert(r.url == "https://prod" && r.authentication == AuthenticationType.basicAuthentication && r.user == "prod-user");
  assert(r.properties == ["sap-client=300", "x=1"] && a.url == "https://sub", "a copy");

  r.password = "secret";
  r.keyStoreId = CertificateId("c1");
  auto flat = flatConfiguration(r, ["c1": "erp.p12"], false);
  assert(flat[0] == ConfigurationEntry("Name", "ERP") && flat[1].value == "HTTP");
  assert(!flat.canFind!(e => e.key == "Password") && flat.canFind(ConfigurationEntry("KeyStoreLocation", "erp.p12")));
  assert(flatConfiguration(r, null, true).canFind(ConfigurationEntry("Password", "secret")));
  assert(basicAuthorization("Aladdin", "open sesame") == "Basic QWxhZGRpbjpvcGVuIHNlc2FtZQ==");
  assert(urlExtras(["URL.headers.X-Api-Key=k", "URL.queries.a=1", "URL.headers.=x"], "headers") == ["X-Api-Key": "k"]);
}
