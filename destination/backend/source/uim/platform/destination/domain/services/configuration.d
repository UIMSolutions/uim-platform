/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Configuration rules of a destination: the URL of its type, the
/// authentications the type supports and the attributes each
/// authentication needs.
///
///   HTTP   http(s)://…              all authentications
///   LDAP   ldap(s)://…              none, basic
///   TCP    host:port                none
///   RFC    optional (jco.* props)   none, basic, principal propagation
///   MAIL   optional (mail.* props)  none, basic, OAuth2 client credentials / password
///
///   BasicAuthentication              user, password
///   OAuth2ClientCredentials          clientId, clientSecret, tokenServiceUrl
///   OAuth2Password                   + user, password
///   OAuth2JWTBearer, …UserTokenExch.  clientId, clientSecret, tokenServiceUrl
///   OAuth2TechnicalUserPropagation   clientId, clientSecret, tokenServiceUrl (on-premise)
///   OAuth2SAMLBearerAssertion        clientId, tokenServiceUrl
///   ClientCertificateAuthentication  keyStoreId
///   PrincipalPropagation             proxy type OnPremise
module uim.platform.destination.domain.services.configuration;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// The URL schemes of a destination type (empty: no URL, or host:port for TCP).
string[] urlSchemes(DestinationType t) pure {
  final switch (t) {
  case DestinationType.http:
    return ["http", "https"];
  case DestinationType.ldap:
    return ["ldap", "ldaps"];
  case DestinationType.rfc:
  case DestinationType.mail:
  case DestinationType.tcp:
    return null;
  }
}

/// The attributes an authentication needs (API names).
string[] requiredAttributes(AuthenticationType a) pure {
  with (AuthenticationType) final switch (a) {
  case noAuthentication:
  case samlAssertion:
  case principalPropagation:
    return null;
  case basicAuthentication:
    return ["user", "password"];
  case oAuth2ClientCredentials:
  case oAuth2JwtBearer:
  case oAuth2UserTokenExchange:
  case oAuth2TechnicalUserPropagation:
    return ["clientId", "clientSecret", "tokenServiceUrl"];
  case oAuth2Password:
    return ["clientId", "clientSecret", "tokenServiceUrl", "user", "password"];
  case oAuth2SamlBearerAssertion:
    return ["clientId", "tokenServiceUrl"];
  case clientCertificateAuthentication:
    return ["keyStoreId"];
  }
}

/// The value of an attribute of the configuration ("" if unset).
string attributeOf(const Destination d, string name) pure {
  switch (name) {
  case "url":
    return d.url;
  case "user":
    return d.user;
  case "password":
    return d.password;
  case "clientId":
    return d.clientId;
  case "clientSecret":
    return d.clientSecret;
  case "tokenServiceUrl":
    return d.tokenServiceUrl;
  case "keyStoreId":
    return d.keyStoreId.value;
  case "trustStoreId":
    return d.trustStoreId.value;
  case "locationId":
    return d.locationId;
  default:
    return "";
  }
}

/// The problems of a configuration as message keys and arguments (empty:
/// complete). Used by validation (the first problem is thrown) and by the
/// connection check (all are reported).
struct ConfigurationProblem {
  string key;
  string[] args;
}

ConfigurationProblem[] configurationProblems(const Destination d) {
  ConfigurationProblem[] problems;
  void add(string key, string[] args...) {
    problems ~= ConfigurationProblem(key, args.dup);
  }

  auto schemes = urlSchemes(d.destinationType);
  if (schemes.length) {
    if (d.url.strip.length == 0)
      add("error.required", "@field.url");
    else if (!isValidUrl(d.url, schemes))
      add("error.invalidUrl", "@field.url", d.url, schemes.map!(s => s ~ "://").join(", "));
  } else if (d.destinationType == DestinationType.tcp) {
    if (d.url.strip.length == 0)
      add("error.required", "@field.url");
    else if (!isValidAddress(d.url))
      add("error.invalidAddress", d.url);
  } else if (d.url.length && !isValidUrl(d.url, ["http", "https", "smtp", "smtps", "imap", "imaps", "pop3", "pop3s"])
    && !isValidAddress(d.url))
    add("error.invalidAddress", d.url);
  if (d.proxyType == ProxyType.privateLink && d.url.strip.length == 0)
    add("error.required", "@field.url");
  if (!allowedAuthentications(d.destinationType).canFind(d.authentication))
    add("error.authenticationType", cast(string) d.authentication, cast(string) d.destinationType);
  foreach (a; requiredAttributes(d.authentication))
    if (attributeOf(d, a).length == 0)
      add("error.authenticationNeeds", cast(string) d.authentication, "@field." ~ a);
  if (d.tokenServiceUrl.length && !isValidUrl(d.tokenServiceUrl, ["http", "https"]))
    add("error.invalidUrl", "@field.tokenServiceUrl", d.tokenServiceUrl, "http://, https://");
  if ((d.authentication == AuthenticationType.principalPropagation
      || d.authentication == AuthenticationType.oAuth2TechnicalUserPropagation) && d.proxyType != ProxyType.onPremise)
    add("error.needsOnPremise", cast(string) d.authentication);
  foreach (v; [d.user, d.clientId, d.tokenServiceUser])
    if (v.length > 256)
      add("error.tooLong", "@field.user", "256");
  return problems;
}

/// Throw the first problem of the configuration (invalid).
void requireConfiguration(const Destination d) {
  auto problems = configurationProblems(d);
  if (problems.length)
    throw DstException.invalid(problems[0].key, problems[0].args);
}

///
unittest {
  Destination d;
  d.url = "https://api.example.com";
  assert(configurationProblems(d).length == 0);
  d.authentication = AuthenticationType.oAuth2ClientCredentials;
  auto p = configurationProblems(d);
  assert(p.length == 3 && p[0].key == "error.authenticationNeeds" && p[0].args[1] == "@field.clientId");
  d.destinationType = DestinationType.ldap;
  assert(configurationProblems(d).map!(x => x.key).canFind("error.authenticationType"));
  d = Destination.init;
  d.destinationType = DestinationType.tcp;
  d.url = "db.internal:5432";
  assert(configurationProblems(d).length == 0);
  d.url = "db.internal";
  assert(configurationProblems(d)[0].key == "error.invalidAddress");
  d = Destination.init;
  d.destinationType = DestinationType.rfc;
  d.authentication = AuthenticationType.principalPropagation;
  assert(configurationProblems(d)[0].key == "error.needsOnPremise");
  d.proxyType = ProxyType.onPremise;
  assert(configurationProblems(d).length == 0, "RFC needs no URL");
  assert(requiredAttributes(AuthenticationType.oAuth2Password).length == 5);
}
