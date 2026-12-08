/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Network access decision of an instance for a client address:
///
///   no active rules          allowed (the instance is open)
///   active rules             the first matching rule by priority (lower
///                            first; deny before allow on equal priority)
///                            decides
///   no rule matches          denied if there is any active allow rule
///                            (allow list), otherwise allowed
module uim.platform.redis.domain.services.access;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

struct AccessDecision {
  bool allowed;
  AccessRuleId ruleId; /// the deciding rule (null: no rule matched)
  string reason; /// "open", "rule", "allowList", "noMatch"
}

AccessDecision decideAccess(const AccessRule[] rules, string address) {
  IpAddress ip;
  if (!parseIpAddress(address, ip))
    throw RdsException.invalid("error.invalidAddress", address);
  AccessRule[] active;
  foreach (r; rules)
    if (r.isActive)
      active ~= cast(AccessRule) r;
  if (active.length == 0)
    return AccessDecision(true, AccessRuleId.init, "open");
  active.sort!((a, b) => a.priority != b.priority ? a.priority < b.priority
      : a.action != b.action ? a.action == AccessAction.deny : a.id.value < b.id.value);
  foreach (r; active) {
    CidrBlock block;
    if (!parseCidr(r.cidr, block) || !block.contains(ip))
      continue;
    return AccessDecision(r.action == AccessAction.allow, r.id, "rule");
  }
  if (active.any!(r => r.action == AccessAction.allow))
    return AccessDecision(false, AccessRuleId.init, "allowList");
  return AccessDecision(true, AccessRuleId.init, "noMatch");
}

///
unittest {
  AccessRule rule(string id, string cidr, AccessAction action, long priority, RuleStatus status = RuleStatus.active) {
    AccessRule r;
    r.id = AccessRuleId(id);
    r.cidr = cidr;
    r.action = action;
    r.priority = priority;
    r.status = status;
    return r;
  }

  assert(decideAccess([], "1.2.3.4").allowed && decideAccess([], "1.2.3.4").reason == "open");
  auto rules = [
    rule("corp", "10.0.0.0/8", AccessAction.allow, 100),
    rule("lab", "10.66.0.0/16", AccessAction.deny, 50),
    rule("off", "0.0.0.0/0", AccessAction.allow, 1, RuleStatus.inactive)
  ];
  assert(decideAccess(rules, "10.1.2.3").allowed && decideAccess(rules, "10.1.2.3").ruleId == AccessRuleId("corp"));
  auto lab = decideAccess(rules, "10.66.1.1");
  assert(!lab.allowed && lab.ruleId == AccessRuleId("lab"));
  auto outside = decideAccess(rules, "8.8.8.8");
  assert(!outside.allowed && outside.reason == "allowList" && outside.ruleId.isNull);
  // deny list only: unmatched addresses pass
  auto denyOnly = [rule("bad", "203.0.113.0/24", AccessAction.deny, 10)];
  assert(decideAccess(denyOnly, "8.8.8.8").allowed && !decideAccess(denyOnly, "203.0.113.9").allowed);
  // equal priority: deny wins
  auto tie = [rule("a", "10.0.0.0/8", AccessAction.allow, 10), rule("b", "10.0.0.0/8", AccessAction.deny, 10)];
  assert(!decideAccess(tie, "10.0.0.1").allowed);
  assert(failsWith(RdsErrorKind.invalid, () { decideAccess(rules, "not-an-ip"); }));
  assert(decideAccess([rule("v6", "2001:db8::/32", AccessAction.allow, 1)], "2001:db8::7").allowed);
}
