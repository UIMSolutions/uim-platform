/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.destination.application.dtos.inputs;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// The configuration of a destination (API names). Secrets (password,
/// clientSecret, tokenServicePassword) are write-only: a sent non-empty
/// value replaces the stored one, "" keeps it; secrets the authentication
/// no longer needs are removed. properties: "key=value" lines.
struct DestinationInput {
  string name;
  string description;
  string destinationType = "HTTP";
  string url;
  string proxyType = "Internet";
  string locationId;
  string authentication = "NoAuthentication";
  string user;
  string password;
  string clientId;
  string clientSecret;
  string tokenServiceUrl;
  string tokenServiceUser;
  string tokenServicePassword;
  string keyStoreId;
  string trustStoreId;
  string level = "subaccount";
  string serviceInstance;
  string[] fragments;
  string[] properties;
  string status = "active";
}

/// A fragment: only the set attributes override the destination ("" =
/// keep the destination's). Secrets as for destinations.
struct FragmentInput {
  string name;
  string description;
  string url;
  string proxyType;
  string locationId;
  string authentication;
  string user;
  string password;
  string clientId;
  string clientSecret;
  string tokenServiceUrl;
  string tokenServiceUser;
  string tokenServicePassword;
  string keyStoreId;
  string trustStoreId;
  string[] properties;
}

/// A certificate upload: content is PEM text or base64 (DER, PKCS#12,
/// JKS); content and password are write-only ("" keeps them). For PEM and
/// DER the details are read from the content; for binary keystores they
/// are entered (validFrom / validTo: ISO dates or timestamps).
struct CertificateInput {
  string name;
  string description;
  string kind = "keystore";
  string format_ = "pem";
  string content;
  string password;
  string subject;
  string issuer;
  string serialNumber;
  string validFrom;
  string validTo;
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
  long maxDestinations;
  long maxCertificates;
  long maxFragments;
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
