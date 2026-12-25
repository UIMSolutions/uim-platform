/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the maintained resources. Requests are complete entities:
/// adapters overlay the request payload on a new or the stored entity.
module uim.platform.agentry.ports.usecases.resources;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

interface IManageResource(E) {
  /// Throws AccessDeniedException if the tenant may not see the resource.
  E[] list(TenantId tenantId);
  /// isNull if it does not exist.
  E get(TenantId tenantId, string id);
  UsecaseResult create(E draft, UserId by);
  UsecaseResult update(E changed, UserId by);
  UsecaseResult remove(TenantId tenantId, string id, UserId by);
}

interface IManageMetadataObjects : IManageResource!MetadataObject {
  /// Compile the elements of a draft definition into its metadata document.
  UsecaseResult generateDefinition(TenantId tenantId, AppDefinitionId id, UserId by);
}

interface IManageClientTransactions : IManageResource!ClientTransaction {
  UsecaseResult apply(TenantId tenantId, string id, UserId by);
  UsecaseResult fail(TenantId tenantId, string id, string errorMessage, UserId by);
  UsecaseResult retry(TenantId tenantId, string id, UserId by);
  UsecaseResult discard(TenantId tenantId, string id, UserId by);
}

interface IManagePushMessages : IManageResource!PushMessage {
  UsecaseResult send(TenantId tenantId, string id, UserId by);
}

/// The tenant registry (kept in the provider tenant).
interface IManageTenants : IManageResource!TenantEntry, ITenantDirectory {
}

/// What other use cases need to know about tenants.
interface ITenantDirectory {
  /// False for suspended tenants. Tenants without an entry are active.
  bool isActive(TenantId tenantId);
  TenantQuota quotaOf(TenantId tenantId);
  /// The provider tenant and all active registered tenants.
  string[] activeTenants();
  bool isProvider(TenantId tenantId);
}
