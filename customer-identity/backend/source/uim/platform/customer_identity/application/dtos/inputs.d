/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.customer_identity.application.dtos.inputs;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// A customer maintained by customer care (Manage). password: write-only
/// (empty keeps the stored one); status locked is set by the lock action.
struct CustomerInput {
  string email;
  string firstName;
  string lastName;
  string phone;
  string locale = "en";
  string country;
  string birthDate;
  string gender = "unspecified";
  string[] segments;
  string profileData;
  string status = "active";
  bool emailVerified;
  string password;
}

/// Link a social or federated identity to a customer (Manage).
struct IdentityLinkInput {
  string customerId;
  string providerId;
  string externalId;
  string email;
  string displayName;
}

struct ConsentStatementInput {
  string name;
  string description;
  string consentType = "termsOfService";
  string legalBasis = "consent";
  string version_ = "1.0.0";
  string documentUrl;
  string text;
  bool required;
  bool active = true;
  long validDays;
}

/// clientSecret: write-only (empty keeps the stored one).
struct IdentityProviderInput {
  string name;
  string description;
  string providerType = "oidc";
  string clientId;
  string clientSecret;
  string issuerUrl;
  string metadataUrl;
  string redirectUri;
  string[] scopes;
  string[] attributeMapping;
  string status = "inactive";
  bool allowRegistration = true;
  bool linkByEmail = true;
  string buttonText;
}

struct ScreenSetInput {
  string name;
  string description;
  string flow = "login";
  string html;
  string css;
  string[] locales;
  string version_ = "1.0.0";
}

struct SitePolicyInput {
  string name;
  string description;
  long passwordMinLength = 10;
  string passwordStrength = "medium";
  bool emailVerificationRequired = true;
  long verificationHours = 72;
  bool mfaRequired;
  string mfaMethod = "none";
  long sessionMinutes = 1440;
  long maxLoginAttempts = 5;
  long lockoutMinutes = 15;
  bool captchaEnabled;
  bool socialLoginEnabled = true;
  bool registrationOpen = true;
  long minimumAge = 16;
  long pendingDays = 7;
  long eventRetentionDays = 365;
}

/// An application (service account); expiresAt: ISO date or timestamp ("" = never).
struct AccountInput {
  string name;
  string description;
  string[] scopes;
  string status = "active";
  string expiresAt;
}

/// Onboarding: adminPassword is the initial password of the tenant's
/// administrator (write-only, only at creation).
struct TenantInput {
  string name;
  string description;
  string plan = "standard";
  string status = "active";
  string adminUser = "admin";
  string adminPassword;
  string contactEmail;
  long maxCustomers;
  long maxIdentityProviders;
  long maxApplications;
}

struct RoleInput {
  string name;
  string description;
  string[] scopes;
}

/// Create a resource: an optional id ("" = generated) and the input.
struct CreateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput input;
}

/// Change a resource (PATCH semantics).
struct UpdateCommand(TInput) {
  TenantId tenantId;
  Caller caller;
  string id;
  Changes!TInput changes;
}

/// A create command with every member of the input set (tests, demo data).
CreateCommand!TInput createCommand(TInput)(TenantId t, Caller caller, string id, TInput input) {
  import std.traits : FieldNameTuple;

  CreateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.input.values = input;
  static foreach (name; FieldNameTuple!TInput)
    c.input.set(name);
  return c;
}

/// An update command changing the given members only.
UpdateCommand!TInput updateCommand(TInput)(TenantId t, Caller caller, string id, TInput values, string[] fields...) {
  UpdateCommand!TInput c;
  c.tenantId = t;
  c.caller = caller;
  c.id = id;
  c.changes.values = values;
  foreach (f; fields)
    c.changes.set(f);
  return c;
}
