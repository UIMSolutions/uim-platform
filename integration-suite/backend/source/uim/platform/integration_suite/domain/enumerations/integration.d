/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive,
/// so "NOT_DEPLOYED", "not-deployed" and "notDeployed" name
/// the same status).
module uim.platform.integration_suite.domain.enumerations.integration;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// Lifecycle of an integration package:
///   draft → released → deprecated (deprecated content cannot be deployed)
enum PackageStatus : string {
  draft = "draft",
  released = "released",
  deprecated_ = "deprecated"
}

/// Runtime state of an integration flow:
///   notDeployed → started (DeployFlow) → notDeployed (UndeployFlow)
///   started → error (the deployment failed) → started (deploy again)
enum RuntimeStatus : string {
  notDeployed = "notDeployed",
  started = "started",
  error_ = "error"
}

enum FlowDirection : string {
  inbound = "inbound",
  outbound = "outbound",
  bidirectional = "bidirectional"
}

/// Sender and receiver adapters of an integration flow.
enum AdapterType : string {
  http_ = "http",
  soap = "soap",
  rest = "rest",
  odata = "odata",
  idoc = "idoc",
  sftp = "sftp",
  jdbc = "jdbc",
  jms = "jms",
  amqp = "amqp",
  kafka = "kafka",
  mail = "mail",
  as2 = "as2",
  successFactors = "successFactors",
  ariba = "ariba",
  processDirect = "processDirect"
}

enum MappingStatus : string {
  draft = "draft",
  active = "active",
  deprecated_ = "deprecated"
}

/// Message formats of the B2B content and of the message mappings.
enum B2bStandard : string {
  edifact = "EDIFACT",
  x12 = "X12",
  idoc = "IDoc",
  xml = "XML",
  json = "JSON",
  csv = "CSV",
  fixedLength = "FixedLength",
  hl7 = "HL7"
}

/// Lifecycle of an API proxy and of an API product:
///   draft → published → deprecated → retired (final); deprecated → published
enum ApiStatus : string {
  draft = "draft",
  published = "published",
  deprecated_ = "deprecated",
  retired = "retired"
}

/// Policies of an API proxy.
enum PolicyType : string {
  verifyApiKey = "verifyApiKey",
  oauth = "oauth",
  quota = "quota",
  spikeArrest = "spikeArrest",
  responseCache = "responseCache",
  cors = "cors",
  jsonToXml = "jsonToXml",
  xmlToJson = "xmlToJson",
  threatProtection = "threatProtection",
  analytics = "analytics"
}

/// A suspended queue takes no messages (publishing skips it).
enum QueueStatus : string {
  active = "active",
  suspended = "suspended"
}

enum SubscriptionStatus : string {
  active = "active",
  inactive = "inactive"
}

enum PartnerType : string {
  customer = "customer",
  supplier = "supplier",
  logisticsProvider = "logisticsProvider",
  bank = "bank",
  subsidiary = "subsidiary"
}

/// Outcome of a processed message (message monitoring):
///   completed   delivered to the receiver
///   failed      the receiver refused it (can be retried)
///   retried     failed, and a retry was started (see the retry's log)
///   cancelled   failed, and an operator gave up on it
enum MessageStatus : string {
  completed = "completed",
  failed = "failed",
  retried = "retried",
  cancelled = "cancelled"
}

/// Events a webhook can subscribe to.
enum string[] webhookEvents = [
  "flow.deployed", "flow.undeployed", "flow.deploymentFailed", "message.failed", "message.completed",
  "package.released", "api.published", "api.retired", "queue.full"
];

enum AccountStatus : string {
  active = "active",
  revoked = "revoked"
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

/// How a tenant was registered: by an administrator of the provider, or by
/// a SaaS subscription (SAP BTP saas-registry) — then without a local
/// administrator (the users come from XSUAA).
enum TenantOrigin : string {
  manual = "manual",
  subscription = "subscription"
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
  security = "security", /// login, password, tokens, service account secrets
  administration = "administration", /// users, roles, tenants, log purge
  configuration = "configuration", /// integration content, APIs, queues, partners, webhooks, accounts
  operation = "operation", /// deployments, messages, events, queue purges
  system = "system" /// start, demo content, housekeeping
}

/// Messages that need an operator (failed, not yet retried or cancelled).
bool needsAttention(MessageStatus s) pure {
  return s == MessageStatus.failed;
}

/// Allowed API lifecycle steps (unchanged is always allowed).
bool isAllowedApiTransition(ApiStatus from, ApiStatus to) pure {
  if (from == to)
    return true;
  final switch (from) {
  case ApiStatus.draft:
    return to == ApiStatus.published || to == ApiStatus.retired;
  case ApiStatus.published:
    return to == ApiStatus.deprecated_;
  case ApiStatus.deprecated_:
    return to == ApiStatus.published || to == ApiStatus.retired;
  case ApiStatus.retired:
    return false;
  }
}

///
unittest {
  assert(needsAttention(MessageStatus.failed) && !needsAttention(MessageStatus.retried));
  assert(isAllowedApiTransition(ApiStatus.draft, ApiStatus.published) && !isAllowedApiTransition(ApiStatus.published, ApiStatus.draft));
  assert(!isAllowedApiTransition(ApiStatus.retired, ApiStatus.published) && isAllowedApiTransition(ApiStatus.deprecated_, ApiStatus.retired));
  assert(cast(string) AdapterType.http_ == "http" && webhookEvents.length == 9);
}
