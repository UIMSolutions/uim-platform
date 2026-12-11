/// Requests and results of the customer flows and of the consent decisions.
module uim.platform.customer_identity.application.dtos.flows;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Where a customer request comes from (activity, consent evidence).
struct ClientInfo {
  string ipAddress;
  string userAgent;
  string device;
}

struct RegistrationRequest {
  TenantId tenantId;
  Caller caller;
  string email;
  string password;
  string firstName;
  string lastName;
  string phone;
  string locale;
  string country;
  string birthDate;
  string profileData;
  string[] consents; /// ids of the statements the customer agreed to
  ClientInfo client;
}

struct RegistrationResult {
  Customer customer;
  bool verificationRequired;
  /// The code of the verification message — only with revealCodes
  /// (development, tests); otherwise it goes to the customer only.
  string verificationCode;
}

struct CustomerLoginRequest {
  TenantId tenantId;
  Caller caller;
  string email;
  string password;
  ClientInfo client;
}

/// A login with a social network or an enterprise identity provider; the
/// claims come from the verified provider token (sub = externalId).
struct SocialLoginRequest {
  TenantId tenantId;
  Caller caller;
  string providerId;
  string externalId;
  string[string] claims;
  ClientInfo client;
}

/// A session: the token only right after the login (it is stored as a hash).
struct SessionResult {
  Customer customer;
  CustomerSession session;
  string token;
  string[] pendingConsents; /// required statements the customer still has to agree to
  bool registered; /// a social login created the customer
  bool linked; /// a social login linked the identity to an existing customer
}

/// A one-time code sent to a customer. code: only with revealCodes.
struct CodeResult {
  string customerId;
  bool sent;
  string code;
  long expiresAt;
}

/// Grant or withdraw a consent (customer care or a site on behalf of the customer).
struct ConsentDecision {
  TenantId tenantId;
  Caller caller;
  string customerId;
  string statementId;
  bool grant = true;
  ConsentSource source = ConsentSource.support;
  string note;
  ClientInfo client;
}

/// The state of a customer's consent to one statement.
struct ConsentOverview {
  ConsentStatement statement;
  ConsentRecord record;
  ConsentState state;
}
