/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.integration_suite.ports.repositories.repositories;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

interface IIntegrationPackageRepository : IIsuRepository!(IntegrationPackage, IntegrationPackageId) {
}

/// Flows reference their package ("packageId") and mapping ("mappingId").
interface IIntegrationFlowRepository : IIsuRepository!(IntegrationFlow, IntegrationFlowId) {
}

/// Mappings reference their package ("packageId").
interface IMessageMappingRepository : IIsuRepository!(MessageMapping, MessageMappingId) {
}

interface IApiProxyRepository : IIsuRepository!(ApiProxy, ApiProxyId) {
}

interface IApiProductRepository : IIsuRepository!(ApiProduct, ApiProductId) {
}

interface IMessageQueueRepository : IIsuRepository!(MessageQueue, MessageQueueId) {
}

/// Subscriptions reference their queue ("queueId").
interface ITopicSubscriptionRepository : IIsuRepository!(TopicSubscription, TopicSubscriptionId) {
}

interface ITradingPartnerRepository : IIsuRepository!(TradingPartner, TradingPartnerId) {
}

/// Message logs reference their flow ("flowId").
interface IMessageLogRepository : IIsuRepository!(MessageLog, MessageLogId) {
  /// Messages processed at or after since (std time).
  size_t countSince(TenantId t, long since);
  /// Messages processed at or after since, newest first.
  MessageLog[] findSince(TenantId t, long since);
  /// Messages processed before the cut-off are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
}

interface IWebhookRepository : IIsuRepository!(Webhook, WebhookId) {
}

interface IServiceAccountRepository : IIsuRepository!(ServiceAccount, ServiceAccountId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IIsuRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IIsuRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IIsuRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IIsuRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct IsuRepositories {
  IIntegrationPackageRepository packages;
  IIntegrationFlowRepository flows;
  IMessageMappingRepository mappings;
  IApiProxyRepository apiProxies;
  IApiProductRepository apiProducts;
  IMessageQueueRepository queues;
  ITopicSubscriptionRepository subscriptions;
  ITradingPartnerRepository partners;
  IMessageLogRepository messages;
  IWebhookRepository webhooks;
  IServiceAccountRepository accounts;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
