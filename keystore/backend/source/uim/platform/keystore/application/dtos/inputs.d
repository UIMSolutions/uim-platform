/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The editable attributes of the maintained resources, as plain values.
/// One input type serves create (defaults below for missing members) and
/// update (PATCH: only the sent members change, see Changes!T).
module uim.platform.keystore.application.dtos.inputs;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// A keystore upload: content is PEM text or base64 of the binary file
/// (JKS, JCEKS, PKCS#12); content and password are write-only ("" keeps
/// them). accountId defaults to the tenant. The level decides which of
/// applicationId and subscriptionId are set.
struct KeystoreInput {
  string name;
  string description;
  string format_ = "p12";
  string level = "account";
  string accountId;
  string applicationId;
  string subscriptionId;
  string content;
  string password;
  string status = "active";
}

/// A key entry: content is PEM text or base64 (DER, raw secret keys) and
/// write-only ("" keeps it). For certificates the details are read from the
/// content; for keys the algorithm is detected (private keys) or entered,
/// validFrom / validTo are optional (ISO dates or timestamps).
struct KeyEntryInput {
  string keystoreId;
  string alias_;
  string description;
  string entryType = "trustedCertificate";
  string format_ = "pem";
  string content;
  string keyAlgorithm;
  string validFrom;
  string validTo;
}

/// A stored password: value is write-only ("" keeps it).
struct KeyPasswordInput {
  string alias_;
  string description;
  string accountId;
  string applicationId;
  string keystoreId;
  string value;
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
  long maxKeystores;
  long maxEntries;
  long maxPasswords;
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
