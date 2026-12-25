/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The engine settings of an instance (one configuration per instance).
module uim.platform.postgres.domain.entities.configuration;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct Configuration {
  mixin TenantEntity!ConfigurationId;

  ServiceInstanceId instanceId;
  string[] auditLogLevels; /// AuditLogLevel values
  string locale = "en_US";
  int maxConnections = 100;
  int workMem = 4096; /// KB
  int sharedBuffersMb = 128;

  void validate() const {
    requireId(instanceId.value, "instanceId");
    if (locale.length == 0 || locale.length > 32 || locale.any!(c => !(c >= 'a' && c <= 'z') && !(c >= 'A' && c <= 'Z')
        && !(c >= '0' && c <= '9') && c != '_' && c != '-' && c != '.'))
      throw PostgresException.invalid("error.invalidLocale", "@field.locale", locale);
    requireRange(maxConnections, 10, 100_000, "maxConnections");
    requireRange(workMem, 64, 2_097_151, "workMem");
    requireRange(sharedBuffersMb, 16, 4_194_304, "sharedBuffersMb");
  }
}

///
unittest {
  Configuration c;
  c.instanceId = ServiceInstanceId("orders");
  c.validate();
  c.locale = "de DE";
  assert(failsWith(PostgresErrorKind.invalid, () { c.validate(); }));
}
