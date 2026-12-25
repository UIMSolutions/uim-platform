/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.usecases.manage.transmit_configurations;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageTransmitConfigurationsUseCase : ResourceUseCase!TransmitConfiguration {
  protected IMobileApplicationRepository applications;

  this(IEntityRepository!TransmitConfiguration repo, IMobileApplicationRepository applications) {
    super(repo);
    this.applications = applications;
  }

  protected override string label() {
    return "Transmit configuration";
  }

  protected override void prepare(ref TransmitConfiguration next, const TransmitConfiguration previous, UserId by,
    ref string[] errors) {
    if (next.name.length == 0)
      errors ~= "name is required";
    if (next.applicationId.isNull)
      errors ~= "applicationId is required";
    if (next.priority < 0)
      errors ~= "priority must not be negative";
    if (next.pollingIntervalSeconds != 0 && next.pollingIntervalSeconds < 30)
      errors ~= "pollingIntervalSeconds must be 0 (off) or at least 30";
    if (next.timeoutSeconds < 5 || next.timeoutSeconds > 3600)
      errors ~= "timeoutSeconds must be between 5 and 3600";
    if (next.retryCount < 0 || next.retryCount > 20)
      errors ~= "retryCount must be between 0 and 20";
    if (errors.length)
      return;
    if (!applications.existsById(next.tenantId, next.applicationId))
      throw new BusinessRuleException("Mobile application '" ~ next.applicationId.value ~ "' does not exist");
    ensureUnique(repo.findByTenant(next.tenantId).any!(e => e.id != next.id && e.applicationId == next.applicationId
        && e.name == next.name), "Transmit configuration '" ~ next.name ~ "' already exists in this application");
  }
}
