/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the integration content (packages, flows, mappings),
/// the API management (proxies, products), the event mesh (queues, topic
/// subscriptions), the trading partners, the message monitor, webhooks,
/// service accounts, the tenant registry and the housekeeping.
module uim.platform.integration_suite.ports.usecases.integration;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// Integration packages (write: Develop). Deleting a package deletes its
/// flows and mappings; refused while one of its flows is deployed.
interface IManagePackages : IManageResource!(IntegrationPackage, IntegrationPackageId, PackageInput) {
}

/// Integration flows (write: Develop; deploy, undeploy, send: Operate).
interface IManageFlows : IManageResource!(IntegrationFlow, IntegrationFlowId, FlowInput) {
  /// Deploy the design time version and start the flow (Operate).
  IntegrationFlow deploy(TenantId t, IntegrationFlowId id, const Caller caller);
  /// Stop the flow and remove it from the runtime (Operate).
  IntegrationFlow undeploy(TenantId t, IntegrationFlowId id, const Caller caller);
  /// Process one message with a started flow (Operate); the result is logged.
  MessageLog send(SendMessageCommand c);
}

/// Message mappings (write: Develop). Deleting a mapping used by a flow is refused.
interface IManageMappings : IManageResource!(MessageMapping, MessageMappingId, MappingInput) {
}

/// API proxies (write: Develop). Status changes follow the API lifecycle.
interface IManageApiProxies : IManageResource!(ApiProxy, ApiProxyId, ApiProxyInput) {
}

/// API products (write: Develop).
interface IManageApiProducts : IManageResource!(ApiProduct, ApiProductId, ApiProductInput) {
}

/// Queues of the event mesh (write: Develop; purge, publish: Operate).
interface IManageQueues : IManageResource!(MessageQueue, MessageQueueId, QueueInput) {
  /// Remove the waiting events (Operate).
  MessageQueue purge(TenantId t, MessageQueueId id, const Caller caller);
  /// Publish an event to a topic (Operate): every matching active
  /// subscription puts it into its queue.
  PublishResult publish(PublishEventCommand c);
}

/// Topic subscriptions (write: Develop).
interface IManageSubscriptions : IManageResource!(TopicSubscription, TopicSubscriptionId, SubscriptionInput) {
}

/// Trading partners (write: Develop).
interface IManagePartners : IManageResource!(TradingPartner, TradingPartnerId, PartnerInput) {
}

/// The message monitor (read: Read; retry, cancel: Operate; delete: Configure).
interface IMonitorMessages {
  MessageLog get(TenantId t, MessageLogId id, const Caller caller);
  /// Newest first.
  MessageLog[] list(TenantId t, const Caller caller);
  /// Process a failed message again (a new log; the old one becomes "retried").
  MessageLog retry(TenantId t, MessageLogId id, const Caller caller);
  /// Give up on a failed message.
  MessageLog cancel(TenantId t, MessageLogId id, const Caller caller);
  void remove(TenantId t, MessageLogId id, const Caller caller);
}

/// Webhooks (write: Configure).
interface IManageWebhooks : IManageResource!(Webhook, WebhookId, WebhookInput) {
  /// Send a test event to the webhook (Configure); returns it with the delivery result.
  Webhook test(TenantId t, WebhookId id, const Caller caller);
}

/// Service accounts (Configure). The secret is returned once by
/// rotateSecret (also right after the creation).
interface IManageAccounts : IManageResource!(ServiceAccount, ServiceAccountId, AccountInput) {
  /// A new secret (the old one stops working); returns the plain secret.
  string rotateSecret(TenantId t, ServiceAccountId id, const Caller caller);
  /// Check client credentials and issue a token (throws unauthorized).
  IssuedToken authenticate(TenantId t, string clientId, string clientSecret);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Purge message logs and audit log entries beyond their retention,
  /// discard queued events beyond the queue retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
