/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A destination fragment: a reusable, partial configuration merged into a
/// destination at lookup time — listed by the destination (always) or
/// requested by the consumer ("fragment" parameter, X-fragment-name in SAP
/// BTP). Set attributes override the destination's; "" keeps them. Typical
/// use: one destination, different credentials or a different URL per
/// consumer or landscape.
module uim.platform.destination.domain.entities.fragment;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct DestinationFragment {
  mixin TenantEntity!FragmentId;

  string name; /// unique per tenant
  string description;
  string url;
  string proxyType; /// "" or a ProxyType
  string locationId;
  string authentication; /// "" or an AuthenticationType
  string user;
  string password; /// sealed
  string clientId;
  string clientSecret; /// sealed
  string tokenServiceUrl;
  string tokenServiceUser;
  string tokenServicePassword; /// sealed
  CertificateId keyStoreId;
  CertificateId trustStoreId;
  string[] properties; /// "key=value", merged (fragment values win)

  /// Names of the set (overriding) attributes, for lists and the audit log.
  string[] overrides() const {
    string[] names;
    foreach (n, v; ["url": url, "proxyType": proxyType, "locationId": locationId, "authentication": authentication,
        "user": user, "password": password, "clientId": clientId, "clientSecret": clientSecret,
        "tokenServiceUrl": tokenServiceUrl, "tokenServiceUser": tokenServiceUser,
        "tokenServicePassword": tokenServicePassword, "keyStoreId": keyStoreId.value,
        "trustStoreId": trustStoreId.value])
      if (v.length)
        names ~= n;
    if (properties.length)
      names ~= "properties";
    return names.sort.array;
  }

  void validate() const {
    requireId(id.value, "fragmentId");
    requireName(name);
    requireMaxLength(description, 1000, "description");
    if (url.length && !isValidUrl(url, ["http", "https", "ldap", "ldaps"]) && !isValidAddress(url))
      throw DstException.invalid("error.invalidUrl", "@field.url", url, "http://, https://, ldap://, ldaps://, host:port");
    if (proxyType.length)
      parseDomainEnum!ProxyType(proxyType, "proxyType");
    if (authentication.length)
      parseDomainEnum!AuthenticationType(authentication, "authentication");
    if (tokenServiceUrl.length)
      requireUrl(tokenServiceUrl, "tokenServiceUrl", ["http", "https"]);
    requireMaxLength(locationId, 64, "locationId");
    foreach (v; [user, clientId, tokenServiceUser])
      requireMaxLength(v, 256, "user");
    normalizeProperties(properties);
  }
}

///
unittest {
  DestinationFragment f;
  f.id = FragmentId("prod");
  f.name = "prod-credentials";
  f.validate();
  assert(f.overrides.length == 0);
  f.authentication = "oauth2clientcredentials";
  f.url = "https://prod.example.com";
  f.properties = ["sap-client=300"];
  f.validate();
  assert(f.overrides == ["authentication", "properties", "url"]);
  f.proxyType = "Moon";
  assert(failsWith(DstErrorKind.invalid, () { f.validate(); }));
}
