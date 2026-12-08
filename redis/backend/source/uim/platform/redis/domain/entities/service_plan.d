/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A service plan of the catalog: the size limits and features an
/// instance may use (memory, connections, bindings, high availability,
/// persistence, backup retention) and the hyperscalers that offer it. Only
/// available plans take new instances; a deprecated plan keeps its instances.
module uim.platform.redis.domain.entities.service_plan;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

/// Upper limits of the catalog.
enum long maxPlanMemoryMb = 262_144; /// 256 GB
enum long maxPlanConnections = 100_000;
enum long maxPlanBindings = 1_000;
enum long maxBackupRetentionDays = 35;

struct ServicePlan {
  mixin TenantEntity!ServicePlanId;

  string name;
  string description;
  string code; /// unique short code ("STD-1G")
  PlanTier tier = PlanTier.standard;
  PlanStatus status = PlanStatus.available;
  string[] hyperscalers; /// values of Hyperscaler
  long memoryMb = 1024; /// maximum memory of an instance
  long maxConnections = 1000;
  long maxBindings = 20;
  bool haSupported; /// replicas across availability zones
  bool persistenceSupported; /// RDB / AOF
  long backupRetentionDays = 7; /// longest retention of backups (0 = no backups)

  bool isAvailable() const {
    return status == PlanStatus.available;
  }

  bool offers(Hyperscaler h) const {
    return hyperscalers.canFind(cast(string) h);
  }

  void validate() const {
    requireId(id.value, "planId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireCode(code);
    if (hyperscalers.length == 0)
      throw RdsException.ruleViolation("rule.planHyperscalers");
    foreach (h; hyperscalers)
      parseDomainEnum!Hyperscaler(h, "hyperscalers");
    requireRange(memoryMb, 1, maxPlanMemoryMb, "memoryMb");
    requireRange(maxConnections, 1, maxPlanConnections, "maxConnections");
    requireRange(maxBindings, 1, maxPlanBindings, "maxBindings");
    requireRange(backupRetentionDays, 0, maxBackupRetentionDays, "backupRetentionDays");
    if (tier == PlanTier.free && (haSupported || memoryMb > 1024))
      throw RdsException.ruleViolation("rule.freePlanLimits");
  }
}

///
unittest {
  ServicePlan p;
  p.id = ServicePlanId("std-1g");
  p.name = "Standard 1 GB";
  p.code = "STD-1G";
  assert(failsWith(RdsErrorKind.ruleViolation, () { p.validate(); }), "hyperscalers required");
  p.hyperscalers = ["aws", "azure"];
  p.validate();
  assert(p.isAvailable && p.offers(Hyperscaler.azure) && !p.offers(Hyperscaler.gcp));
  p.hyperscalers = ["ibm"];
  assert(failsWith(RdsErrorKind.invalid, () { p.validate(); }));
  p.hyperscalers = ["aws"];
  p.memoryMb = 0;
  assert(failsWith(RdsErrorKind.invalid, () { p.validate(); }));
  p.memoryMb = 2048;
  p.tier = PlanTier.free;
  assert(failsWith(RdsErrorKind.ruleViolation, () { p.validate(); }), "free plans stay small");
}
