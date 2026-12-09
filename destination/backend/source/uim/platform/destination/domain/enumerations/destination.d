/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_"
/// insensitive). Type, proxy type and authentication use the names of the
/// SAP BTP Destination service ("HTTP", "OnPremise",
/// "OAuth2ClientCredentials"), so exported destinations import there.
module uim.platform.destination.domain.enumerations.destination;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// Kind of remote system.
enum DestinationType : string {
  http = "HTTP", /// web APIs (REST, OData, SOAP)
  rfc = "RFC", /// ABAP remote function calls (jco.* properties)
  mail = "MAIL", /// SMTP, IMAP, POP3 (mail.* properties)
  ldap = "LDAP", /// directories (ldap:// or ldaps://)
  tcp = "TCP" /// plain TCP (host:port)
}

/// Network route to the remote system.
enum ProxyType : string {
  internet = "Internet", /// directly
  onPremise = "OnPremise", /// through the Cloud Connector (location id)
  privateLink = "PrivateLink" /// private endpoint of a hyperscaler
}

/// How the consumer authenticates at the remote system.
enum AuthenticationType : string {
  noAuthentication = "NoAuthentication",
  basicAuthentication = "BasicAuthentication",
  oAuth2ClientCredentials = "OAuth2ClientCredentials",
  oAuth2Password = "OAuth2Password",
  oAuth2JwtBearer = "OAuth2JWTBearer",
  oAuth2UserTokenExchange = "OAuth2UserTokenExchange",
  oAuth2SamlBearerAssertion = "OAuth2SAMLBearerAssertion",
  oAuth2TechnicalUserPropagation = "OAuth2TechnicalUserPropagation",
  clientCertificateAuthentication = "ClientCertificateAuthentication",
  principalPropagation = "PrincipalPropagation",
  samlAssertion = "SAMLAssertion"
}

/// Destinations of the subaccount (tenant) or of one service instance; a
/// lookup with an instance prefers the instance's destination.
enum DestinationLevel : string {
  subaccount = "subaccount",
  serviceInstance = "serviceInstance"
}

/// Inactive destinations are not found by lookups.
enum DestinationStatus : string {
  active = "active",
  inactive = "inactive"
}

/// Result of the last connection check.
enum ConnectionStatus : string {
  unchecked = "unchecked",
  ok = "ok", /// reachable (HTTP 2xx/3xx) or configuration complete
  warning = "warning", /// reachable but refused (HTTP 4xx), or not verifiable from here (on-premise, non-HTTP)
  failed = "failed" /// unreachable, server error or incomplete configuration
}

/// Keystore: own key and certificate (client certificate authentication);
/// truststore: certificates of the remote system to trust.
enum CertificateKind : string {
  keystore = "keystore",
  truststore = "truststore"
}

enum CertificateFormat : string {
  pem = "pem", /// text, "-----BEGIN CERTIFICATE-----"
  der = "der", /// binary X.509 (base64 in the API)
  p12 = "p12", /// PKCS#12 (base64)
  pfx = "pfx", /// PKCS#12 (base64)
  jks = "jks" /// Java keystore (base64)
}

/// Validity of a certificate (computed from validFrom / validTo).
enum CertificateStatus : string {
  valid = "valid",
  expiring = "expiring", /// within certificateWarningDays
  expired = "expired",
  notYetValid = "notYetValid",
  unknown = "unknown" /// validity not known (binary keystores without dates)
}

/// Subscription plan of a tenant (default quotas).
enum TenantPlan : string {
  free = "free",
  standard = "standard",
  enterprise = "enterprise"
}

/// A suspended tenant cannot log in or call the service.
enum TenantStatus : string {
  active = "active",
  suspended = "suspended"
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, tenants, log purge
  configuration = "configuration", /// destinations, fragments, certificates
  operation = "operation", /// lookups, connection checks, imports
  system = "system" /// start, demo content, housekeeping
}

/// The OAuth2 flows (a token service is involved).
bool isOAuth2(AuthenticationType a) pure {
  return (cast(string) a).startsWith("OAuth2");
}

/// Flows that need the user of the calling application (a user JWT); a
/// lookup without one returns an error token, as in SAP BTP.
bool needsUserToken(AuthenticationType a) pure {
  return a == AuthenticationType.oAuth2JwtBearer || a == AuthenticationType.oAuth2UserTokenExchange
    || a == AuthenticationType.oAuth2SamlBearerAssertion || a == AuthenticationType.principalPropagation
    || a == AuthenticationType.samlAssertion;
}

/// The authentications a destination type supports.
AuthenticationType[] allowedAuthentications(DestinationType t) pure {
  with (AuthenticationType) final switch (t) {
  case DestinationType.http:
    return [
      noAuthentication, basicAuthentication, oAuth2ClientCredentials, oAuth2Password, oAuth2JwtBearer,
      oAuth2UserTokenExchange, oAuth2SamlBearerAssertion, oAuth2TechnicalUserPropagation,
      clientCertificateAuthentication, principalPropagation, samlAssertion
    ];
  case DestinationType.rfc:
    return [noAuthentication, basicAuthentication, principalPropagation];
  case DestinationType.mail:
    return [noAuthentication, basicAuthentication, oAuth2ClientCredentials, oAuth2Password];
  case DestinationType.ldap:
    return [noAuthentication, basicAuthentication];
  case DestinationType.tcp:
    return [noAuthentication];
  }
}

///
unittest {
  assert(isOAuth2(AuthenticationType.oAuth2Password) && !isOAuth2(AuthenticationType.basicAuthentication));
  assert(needsUserToken(AuthenticationType.principalPropagation) && !needsUserToken(AuthenticationType.oAuth2ClientCredentials));
  assert(allowedAuthentications(DestinationType.tcp) == [AuthenticationType.noAuthentication]);
  assert(allowedAuthentications(DestinationType.rfc).canFind(AuthenticationType.principalPropagation));
  assert(cast(string) DestinationType.http == "HTTP" && cast(string) ProxyType.onPremise == "OnPremise");
}
