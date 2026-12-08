/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Matching of events against conditions and subscriptions (SAP Alert
/// Notification semantics):
///
///   condition     the property of the event (a tag by its key) compared
///                 by the predicate; text comparisons ignore case;
///                 lessThan / greaterThan compare numbers numerically,
///                 severities by rank (info < notice < warning < error <
///                 fatal) and other texts lexically
///   subscription  active (enabled, not snoozed); every mandatory condition
///                 matches; the other conditions are grouped by property:
///                 one match per group suffices (OR), every group must
///                 match (AND). A missing condition matches nothing.
module uim.platform.alert_notification.domain.services.matching;

import std.uni : icmp, toLower;
import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// The value of the property (present = false for an absent tag or an empty text).
string propertyOf(const AlertEvent e, PropertyKey key, string tagKey, out bool present) {
  string v;
  final switch (key) {
  case PropertyKey.eventType:
    v = e.eventType;
    break;
  case PropertyKey.category:
    v = cast(string) e.category;
    break;
  case PropertyKey.severity:
    v = cast(string) e.severity;
    break;
  case PropertyKey.subject:
    v = e.subject;
    break;
  case PropertyKey.body:
    v = e.body;
    break;
  case PropertyKey.region:
    v = e.region;
    break;
  case PropertyKey.resourceName:
    v = e.resourceName;
    break;
  case PropertyKey.resourceType:
    v = e.resourceType;
    break;
  case PropertyKey.resourceInstance:
    v = e.resourceInstance;
    break;
  case PropertyKey.tag:
    present = tagValue(e.tags, tagKey, v);
    return v;
  }
  present = v.length > 0;
  return v;
}

/// -1, 0, 1: numbers numerically, severities by rank, texts ignoring case.
private int compareValues(string actual, string expected, PropertyKey key) {
  import std.conv : ConvException;

  if (key == PropertyKey.severity) {
    auto a = severityRank(domainEnumOr!EventSeverity(actual, EventSeverity.info));
    auto b = severityRank(domainEnumOr!EventSeverity(expected, EventSeverity.info));
    return a < b ? -1 : a > b ? 1 : 0;
  }
  try {
    auto a = actual.strip.to!double;
    auto b = expected.strip.to!double;
    return a < b ? -1 : a > b ? 1 : 0;
  } catch (ConvException) {
  }
  auto c = icmp(actual, expected);
  return c < 0 ? -1 : c > 0 ? 1 : 0;
}

bool conditionMatches(const Condition c, const AlertEvent e) {
  bool present;
  auto actual = propertyOf(e, c.propertyKey, c.tagKey, present);
  auto a = actual.toLower;
  auto x = c.propertyValue.toLower;
  final switch (c.predicate) {
  case Predicate.exists:
    return present;
  case Predicate.notExists:
    return !present;
  case Predicate.equals:
    return present && a == x;
  case Predicate.notEquals:
    return !present || a != x;
  case Predicate.contains:
    return present && a.canFind(x);
  case Predicate.notContains:
    return !present || !a.canFind(x);
  case Predicate.startsWith:
    return present && a.startsWith(x);
  case Predicate.endsWith:
    return present && a.endsWith(x);
  case Predicate.lessThan:
    return present && compareValues(actual, c.propertyValue, c.propertyKey) < 0;
  case Predicate.greaterThan:
    return present && compareValues(actual, c.propertyValue, c.propertyKey) > 0;
  }
}

/// Does the active subscription route the event? conditions: the conditions
/// of the tenant by id.
bool subscriptionMatches(const Subscription s, const Condition[string] conditions, const AlertEvent e, long now) {
  if (!s.isActiveAt(now) || s.conditionIds.length == 0)
    return false;
  bool[string] groups; // group → matched
  foreach (id; s.conditionIds) {
    auto c = id in conditions;
    if (c is null)
      return false;
    auto matched = conditionMatches(*c, e);
    if (c.mandatory) {
      if (!matched)
        return false;
      continue;
    }
    auto g = c.groupKey;
    groups[g] = groups.get(g, false) || matched;
  }
  foreach (_, matched; groups)
    if (!matched)
      return false;
  return true;
}

///
unittest {
  Condition cond(string id, PropertyKey key, Predicate p, string value, bool mandatory = false, string tag = "") {
    Condition c;
    c.id = ConditionId(id);
    c.propertyKey = key;
    c.predicate = p;
    c.propertyValue = value;
    c.mandatory = mandatory;
    c.tagKey = tag;
    return c;
  }

  AlertEvent e;
  e.eventType = "DeploymentFailed";
  e.severity = EventSeverity.error;
  e.category = EventCategory.exception_;
  e.subject = "Deployment of orders failed";
  e.region = "eu10";
  e.tags = ["env=prod", "retries=3", "team=platform"];

  assert(conditionMatches(cond("a", PropertyKey.eventType, Predicate.equals, "deploymentfailed"), e), "ignores case");
  assert(conditionMatches(cond("a", PropertyKey.subject, Predicate.contains, "ORDERS"), e));
  assert(conditionMatches(cond("a", PropertyKey.subject, Predicate.startsWith, "deploy"), e));
  assert(!conditionMatches(cond("a", PropertyKey.subject, Predicate.endsWith, "orders"), e));
  assert(conditionMatches(cond("a", PropertyKey.severity, Predicate.greaterThan, "warning"), e));
  assert(!conditionMatches(cond("a", PropertyKey.severity, Predicate.greaterThan, "error"), e));
  assert(conditionMatches(cond("a", PropertyKey.severity, Predicate.lessThan, "fatal"), e));
  assert(conditionMatches(cond("a", PropertyKey.tag, Predicate.greaterThan, "2", false, "retries"), e), "numeric");
  assert(!conditionMatches(cond("a", PropertyKey.tag, Predicate.greaterThan, "10", false, "retries"), e), "not lexical");
  assert(conditionMatches(cond("a", PropertyKey.tag, Predicate.exists, "", false, "team"), e));
  assert(conditionMatches(cond("a", PropertyKey.tag, Predicate.notExists, "", false, "owner"), e));
  assert(conditionMatches(cond("a", PropertyKey.tag, Predicate.notEquals, "x", false, "owner"), e), "absent ≠ x");
  assert(!conditionMatches(cond("a", PropertyKey.resourceName, Predicate.equals, ""), e));
  assert(conditionMatches(cond("a", PropertyKey.resourceName, Predicate.notExists, ""), e));

  Condition[string] all;
  foreach (c; [
      cond("prod", PropertyKey.tag, Predicate.equals, "prod", true, "env"),
      cond("deploy", PropertyKey.eventType, Predicate.equals, "DeploymentFailed"),
      cond("crash", PropertyKey.eventType, Predicate.equals, "AppCrashed"),
      cond("eu", PropertyKey.region, Predicate.startsWith, "eu"),
      cond("us", PropertyKey.region, Predicate.startsWith, "us"),
      cond("dev", PropertyKey.tag, Predicate.equals, "dev", true, "env")
    ])
    all[c.id.value] = c;
  Subscription s;
  s.conditionIds = ["prod", "deploy", "crash", "eu", "us"];
  assert(subscriptionMatches(s, all, e, 0), "(deploy OR crash) AND (eu OR us) AND prod");
  s.conditionIds = ["crash", "eu"];
  assert(!subscriptionMatches(s, all, e, 0), "the eventType group fails");
  s.conditionIds = ["deploy", "dev"];
  assert(!subscriptionMatches(s, all, e, 0), "a mandatory condition fails");
  s.conditionIds = ["deploy", "ghost"];
  assert(!subscriptionMatches(s, all, e, 0), "missing condition");
  s.conditionIds = ["deploy"];
  s.snoozedUntil = 10;
  assert(!subscriptionMatches(s, all, e, 5) && subscriptionMatches(s, all, e, 10));
}
