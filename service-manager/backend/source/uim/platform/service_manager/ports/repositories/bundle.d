/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All repositories (passed to the interactors as one bundle).
module uim.platform.service_manager.ports.repositories.bundle;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

struct ServiceManagerRepositories {
  IPlatformRepository platforms;
  IServiceBrokerRepository brokers;
  IServiceOfferingRepository offerings;
  IServicePlanRepository plans;
  IServiceInstanceRepository instances;
  IServiceBindingRepository bindings;
  IOperationRepository operations;
  ILabelRepository labels;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
  IStoredFileRepository files;
}
