/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A PostgreSQL instance of the tenant: plan, engine version, size, location and
/// endpoint. Only active instances take bindings, backups and maintenance.
module uim.platform.postgres.domain.entities.service_instance;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct ServiceInstance {
  mixin TenantEntity!ServiceInstanceId;

  string name;
  string description;
  ServicePlanId planId;
  Hyperscaler hyperscaler = Hyperscaler.aws;
  string region; /// e.g. "eu-central-1"
  PostgresVersion engineVersion = PostgresVersion.v16;
  int memoryGb = 4;
  int storageGb = 20;
  string host; /// known once the instance is provisioned
  int port = 5432;
  string dbName = "postgres";
  bool sslEnabled = true;
  bool multiAz;
  InstanceStatus status = InstanceStatus.provisioning;
  long provisionedAt; /// first activation (computed)

  bool isActive() const {
    return status == InstanceStatus.active;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireId(planId.value, "planId");
    requireText(region, "region");
    requireMaxLength(region, 100, "region");
    requireRange(memoryGb, 1, 4096, "memoryGb");
    requireRange(storageGb, 5, 65_536, "storageGb");
    requireHostName(host, "host");
    requireRange(port, 1, 65_535, "port");
    requireSqlName(dbName, "dbName");
    if (isActive && host.length == 0)
      throw PostgresException.ruleViolation("rule.instanceHost", name);
  }
}

///
unittest {
  ServiceInstance i;
  i.name = "Orders";
  i.planId = ServicePlanId("standard");
  assert(failsWith(PostgresErrorKind.invalid, () { i.validate(); }), "the region is required");
  i.region = "eu-central-1";
  i.host = "orders.db.example.com";
  i.validate();
  i.host = "evil host/";
  assert(failsWith(PostgresErrorKind.invalid, () { i.validate(); }));
  i.host = "";
  i.status = InstanceStatus.active;
  assert(failsWith(PostgresErrorKind.ruleViolation, () { i.validate(); }), "an active instance has an endpoint");
  i.status = InstanceStatus.stopped;
  i.dbName = "a; drop table";
  assert(failsWith(PostgresErrorKind.invalid, () { i.validate(); }));
}
