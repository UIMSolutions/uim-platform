/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A network access rule of an instance: clients from a CIDR block are
/// allowed or denied. Rules are evaluated by priority (lowest first); see
/// domain.services.access for the decision.
module uim.platform.redis.domain.entities.access_rule;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

struct AccessRule {
  mixin TenantEntity!AccessRuleId;

  ServiceInstanceId instanceId;
  string cidr; /// canonical CIDR block ("10.0.0.0/8")
  AccessAction action = AccessAction.allow;
  long priority = 100; /// 1-1000, lower first
  string description;
  RuleStatus status = RuleStatus.active;

  bool isActive() const {
    return status == RuleStatus.active;
  }

  void validate() const {
    requireId(id.value, "ruleId");
    if (instanceId.isNull)
      throw RdsException.invalid("error.required", "@field.instanceId");
    requireCidr(cidr);
    requireRange(priority, 1, 1000, "priority");
    requireMaxLength(description, 500, "description");
  }
}

///
unittest {
  AccessRule r;
  r.id = AccessRuleId("r1");
  r.instanceId = ServiceInstanceId("i1");
  r.cidr = "10.0.0.0/8";
  r.validate();
  r.cidr = "10.0.0.1/8";
  assert(failsWith(RdsErrorKind.invalid, () { r.validate(); }));
  r.cidr = "10.0.0.0/8";
  r.priority = 0;
  assert(failsWith(RdsErrorKind.invalid, () { r.validate(); }));
}
