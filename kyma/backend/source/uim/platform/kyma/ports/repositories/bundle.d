/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.kyma.ports.repositories.bundle;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// All driven persistence ports, handed to the interactors by the container.
struct KymaRepositories {
  IEnvironmentRepository environments;
  INamespaceRepository namespaces;
  IFunctionRepository functions;
  IApiRuleRepository apiRules;
  IServiceInstanceRepository serviceInstances;
  IServiceBindingRepository serviceBindings;
  IEventSubscriptionRepository subscriptions;
  IModuleRepository modules;
  IApplicationRepository applications;

  IUserRepository users;
  IRoleRepository roles;
  ITenantEntryRepository tenants;
  INotificationRepository notifications;

  IStoredFileRepository files; /// metadata
  IFileStorage fileContents;

  /// Groups the writes of a use case.
  IWriteBatch batch;
}
