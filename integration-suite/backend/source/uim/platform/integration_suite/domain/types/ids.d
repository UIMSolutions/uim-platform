/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Typed identifiers and identifier rules. TenantId and UserId come from
/// uim-framework (uim.service).
module uim.platform.integration_suite.domain.types.ids;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct IntegrationPackageId { mixin IdTemplate!IntegrationPackageId; }
struct IntegrationFlowId { mixin IdTemplate!IntegrationFlowId; }
struct MessageMappingId { mixin IdTemplate!MessageMappingId; }
struct ApiProxyId { mixin IdTemplate!ApiProxyId; }
struct ApiProductId { mixin IdTemplate!ApiProductId; }
struct MessageQueueId { mixin IdTemplate!MessageQueueId; }
struct TopicSubscriptionId { mixin IdTemplate!TopicSubscriptionId; }
struct TradingPartnerId { mixin IdTemplate!TradingPartnerId; }
/// A processed message of the integration runtime (message monitoring).
struct MessageLogId { mixin IdTemplate!MessageLogId; }
struct WebhookId { mixin IdTemplate!WebhookId; }
struct ServiceAccountId { mixin IdTemplate!ServiceAccountId; }
/// The registry entry of a tenant (its value is the tenant id).
struct TenantEntryId { mixin IdTemplate!TenantEntryId; }
struct RoleId { mixin IdTemplate!RoleId; }
struct UserAccountId { mixin IdTemplate!UserAccountId; }
struct LogEntryId { mixin IdTemplate!LogEntryId; }
/// A file of the file storage (integration artifacts: WSDL, XSD, certificates, …).
struct StoredFileId { mixin IdTemplate!StoredFileId; }

enum size_t maxIdLength = 64;

/// A new identifier for server generated resources: 16 lowercase hex
/// characters (short enough for URLs, logs and keys).
string newResourceId() @trusted {
  import std.uuid : randomUUID;
  import std.array : replace;

  return randomUUID().toString.replace("-", "")[0 .. 16];
}

/// [A-Za-z0-9] followed by up to 63 of [A-Za-z0-9._-] (technical names
/// such as "order-to-cash", "sap.s4.orders" or "ops_team" qualify).
bool isValidId(string id) pure {
  if (id.length == 0 || id.length > maxIdLength)
    return false;
  foreach (i, c; id) {
    auto alnum = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
    if (i == 0 && !alnum)
      return false;
    if (!alnum && c != '.' && c != '_' && c != '-')
      return false;
  }
  return true;
}

void requireId(string id, string field) {
  if (!isValidId(id))
    throw IsuException.invalid("error.invalidId", "@field." ~ field, id);
}

/// A requested id, or a generated one.
string idOrNew(string requested, string field = "id") {
  auto id = requested.strip;
  if (id.length == 0)
    return newResourceId();
  requireId(id, field);
  return id;
}

/// An optional reference: "" or a valid id.
void requireOptionalId(string id, string field) {
  if (id.length)
    requireId(id, field);
}

///
unittest {
  auto a = newResourceId();
  assert(a.length == 16 && a != newResourceId());
  assert(IntegrationFlowId("a").value == "a" && MessageLogId.init.isNull);
  assert(isValidId("order-to-cash") && isValidId("v1.2_a") && !isValidId("-a") && !isValidId("a b") && !isValidId(""));
  assert(idOrNew("").length == 16 && idOrNew("my-id") == "my-id");
  assert(failsWith(IsuErrorKind.invalid, () { idOrNew("a/b"); }));
  requireOptionalId("", "packageId");
}
