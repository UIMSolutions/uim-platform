/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A destination: how an application reaches a remote system — type, URL,
/// network route (proxy type, Cloud Connector location), authentication
/// with its credentials and certificates, and additional properties
/// ("sap-client=100", "jco.client.ashost=…", "URL.headers.<name>=…").
/// Fragments listed in `fragments` are merged in at every lookup.
///
/// Secrets (password, clientSecret, tokenServicePassword) are stored
/// sealed by the secret cipher ("enc:v1:…") and never leave the service
/// except through a lookup (Lookup scope).
module uim.platform.destination.domain.entities.destination;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct Destination {
  mixin TenantEntity!DestinationId;

  string name; /// unique per tenant, level and service instance
  string description;
  DestinationType destinationType = DestinationType.http;
  string url; /// HTTP: http(s)://…; LDAP: ldap(s)://…; TCP: host:port; RFC, MAIL: optional
  ProxyType proxyType = ProxyType.internet;
  string locationId; /// Cloud Connector location (on-premise)
  AuthenticationType authentication = AuthenticationType.noAuthentication;
  string user;
  string password; /// sealed
  string clientId;
  string clientSecret; /// sealed
  string tokenServiceUrl;
  string tokenServiceUser;
  string tokenServicePassword; /// sealed
  CertificateId keyStoreId; /// client certificate (keystore)
  CertificateId trustStoreId; /// certificates of the remote system (truststore)
  DestinationLevel level = DestinationLevel.subaccount;
  string serviceInstance; /// level serviceInstance: the instance
  string[] fragments; /// ids of fragments merged in at every lookup
  string[] properties; /// additional properties "key=value"
  DestinationStatus status = DestinationStatus.active;
  ConnectionStatus checkStatus = ConnectionStatus.unchecked;
  string checkMessage;
  long checkedAt; /// std time of the last connection check
  long lookups; /// number of lookups
  long lastLookupAt; /// std time

  bool isActive() const {
    return status == DestinationStatus.active;
  }

  bool hasPassword() const {
    return password.length > 0;
  }

  bool hasClientSecret() const {
    return clientSecret.length > 0;
  }

  /// The scope of the name: "" (subaccount) or the service instance.
  string nameScope() const {
    return level == DestinationLevel.serviceInstance ? serviceInstance : "";
  }

  void validate() const {
    requireId(id.value, "destinationId");
    requireName(name);
    requireMaxLength(description, 1000, "description");
    if (level == DestinationLevel.serviceInstance)
      requireId(serviceInstance, "serviceInstance");
    else if (serviceInstance.length)
      throw DstException.invalid("error.instanceWithoutLevel");
    requireMaxLength(locationId, 64, "locationId");
    foreach (f; fragments)
      requireId(f, "fragmentId");
    if (fragments.length > 10)
      throw DstException.invalid("error.tooManyValues", "@field.fragments", "10");
    normalizeProperties(properties);
    // url, authentication and credentials: see domain.services.configuration
    requireConfiguration(this);
  }
}

///
unittest {
  Destination d;
  d.id = DestinationId("erp");
  d.name = "ERP";
  assert(failsWith(DstErrorKind.invalid, () { d.validate(); }), "HTTP needs a URL");
  d.url = "https://erp.example.com";
  d.validate();
  d.authentication = AuthenticationType.basicAuthentication;
  assert(failsWith(DstErrorKind.invalid, () { d.validate(); }), "basic needs user and password");
  d.user = "svc";
  d.password = "enc:v1:x";
  d.validate();
  assert(d.hasPassword && d.isActive && d.nameScope == "");
  d.serviceInstance = "i1";
  assert(failsWith(DstErrorKind.invalid, () { d.validate(); }), "instance without level");
  d.level = DestinationLevel.serviceInstance;
  d.validate();
  assert(d.nameScope == "i1");
}
