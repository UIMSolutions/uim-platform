/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Evaluation of a flag for a context (pure): the decision every
/// application gets, the same in the SDK API, the evaluation console and
/// the tests.
///
///   archived           → off variation (reason "archived")
///   disabled           → off variation (reason "off")
///   enabled            → the first enabled rule (ascending priority, then
///                        creation order) that matches: its variation
///                        (reason "rule"); otherwise the default variation
///                        (reason "default")
///
/// Percentage rollouts are sticky: bucket = crc32(flag name ":" identifier)
/// mod 100; the identifier matches if bucket < percentage. Contexts without
/// an identifier never match identifier or percentage rules.
module uim.platform.feature_flags.domain.services.evaluation;

import std.digest.crc : crc32Of;
import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// Who asks: an identifier (user, tenant, device …) and attributes.
struct EvaluationContext {
  string identifier;
  string[string] attributes;
}

/// What the flag serves.
struct EvaluationOutcome {
  string variation;
  EvaluationReason reason;
  RuleId ruleId; /// the matching rule (reason "rule")
  string ruleName;
}

/// The sticky bucket (0-99) of an identifier for a flag.
uint rolloutBucket(string flagName, string identifier) @trusted pure nothrow {
  auto h = crc32Of(cast(const(ubyte)[])(flagName ~ ":" ~ identifier));
  uint value = h[0] | (h[1] << 8) | (h[2] << 16) | (cast(uint) h[3] << 24);
  return value % 100;
}

/// Rules in evaluation order: enabled ones, ascending priority, then creation.
const(Rule)[] orderedRules(const Rule[] rules) {
  size_t[] order;
  foreach (i, r; rules)
    if (r.enabled)
      order ~= i;
  order.sort!((x, y) {
    auto a = &rules[x], b = &rules[y];
    return a.priority != b.priority ? a.priority < b.priority
      : (a.createdAt != b.createdAt ? a.createdAt < b.createdAt : a.id.value < b.id.value);
  });
  return order.map!(i => rules[i]).array;
}

private bool isNumber(string text, out double value) @trusted {
  try {
    value = text.strip.to!double;
    return value == value;
  } catch (Exception) {
    return false;
  }
}

/// The comparison of an attribute rule.
bool compareAttribute(string actual, RuleOperator op, const string[] values) {
  import std.uni : icmp, toLower;

  auto a = actual.strip;
  auto lower = a.toLower;
  auto first = values.length ? values[0].strip : "";
  final switch (op) {
  case RuleOperator.equals:
    return icmp(a, first) == 0;
  case RuleOperator.notEquals:
    return icmp(a, first) != 0;
  case RuleOperator.in_:
    return values.any!(v => icmp(a, v.strip) == 0);
  case RuleOperator.notIn:
    return !values.any!(v => icmp(a, v.strip) == 0);
  case RuleOperator.contains:
    return lower.canFind(first.toLower);
  case RuleOperator.startsWith:
    return lower.startsWith(first.toLower);
  case RuleOperator.endsWith:
    return lower.endsWith(first.toLower);
  case RuleOperator.greaterThan:
  case RuleOperator.lessThan:
    double x, y;
    auto greater = op == RuleOperator.greaterThan;
    if (isNumber(a, x) && isNumber(first, y))
      return greater ? x > y : x < y;
    auto c = icmp(a, first);
    return greater ? c > 0 : c < 0;
  }
}

/// Does the rule match the context (for the flag of the given name)?
bool ruleMatches(const Rule r, string flagName, const EvaluationContext ctx) {
  final switch (r.ruleType) {
  case RuleType.identifiers:
    return ctx.identifier.length > 0 && r.identifiers.canFind(ctx.identifier);
  case RuleType.percentage:
    return ctx.identifier.length > 0 && rolloutBucket(flagName, ctx.identifier) < cast(uint) r.percentage;
  case RuleType.attribute:
    auto value = r.attribute in ctx.attributes;
    if (value is null) // a missing attribute only fulfils the negations
      return r.operator_ == RuleOperator.notEquals || r.operator_ == RuleOperator.notIn;
    return compareAttribute(*value, r.operator_, r.values);
  }
}

/// Evaluate a flag with its rules for a context.
EvaluationOutcome evaluateFlag(const FeatureFlag flag, const Rule[] rules, const EvaluationContext ctx) {
  if (flag.isArchived)
    return EvaluationOutcome(flag.offVariation, EvaluationReason.archived);
  if (!flag.isEnabled)
    return EvaluationOutcome(flag.offVariation, EvaluationReason.off);
  foreach (r; orderedRules(rules))
    if (r.flagId == flag.id && flag.hasVariation(r.variation) && ruleMatches(r, flag.name, ctx))
      return EvaluationOutcome(r.variation, EvaluationReason.rule, r.id, r.name);
  return EvaluationOutcome(flag.defaultVariation, EvaluationReason.fallthrough);
}

/// Of n identifiers, how many a percentage rule would reach (tests, demo).
size_t reachedOf(string flagName, int percentage, size_t n) {
  size_t reached;
  foreach (i; 0 .. n)
    if (rolloutBucket(flagName, "user-" ~ i.to!string) < cast(uint) percentage)
      reached++;
  return reached;
}

///
unittest {
  FeatureFlag f;
  f.id = FlagId("f");
  f.name = "new-checkout";
  f.variations = ["true", "false"];
  f.defaultVariation = "false";
  f.offVariation = "false";
  Rule beta, eu, share, off;
  beta.id = RuleId("beta");
  beta.flagId = f.id;
  beta.priority = 10;
  beta.identifiers = ["ada"];
  beta.variation = "true";
  eu.id = RuleId("eu");
  eu.flagId = f.id;
  eu.priority = 20;
  eu.ruleType = RuleType.attribute;
  eu.attribute = "country";
  eu.operator_ = RuleOperator.in_;
  eu.values = ["DE", "AT"];
  eu.variation = "true";
  share.id = RuleId("share");
  share.flagId = f.id;
  share.priority = 30;
  share.ruleType = RuleType.percentage;
  share.percentage = 100;
  share.variation = "true";
  share.enabled = false;
  auto rules = [share, eu, beta];

  assert(evaluateFlag(f, rules, EvaluationContext("ada")).reason == EvaluationReason.off, "disabled flag");
  f.state = FlagState.enabled;
  auto o = evaluateFlag(f, rules, EvaluationContext("ada"));
  assert(o.variation == "true" && o.reason == EvaluationReason.rule && o.ruleId == RuleId("beta"));
  o = evaluateFlag(f, rules, EvaluationContext("bob", ["country": "de"]));
  assert(o.ruleId == RuleId("eu"), "attribute values ignore case");
  o = evaluateFlag(f, rules, EvaluationContext("bob", ["country": "FR"]));
  assert(o.variation == "false" && o.reason == EvaluationReason.fallthrough, "the disabled rule is skipped");
  f.state = FlagState.archived;
  assert(evaluateFlag(f, rules, EvaluationContext("ada")).reason == EvaluationReason.archived);

  // percentage rollouts are sticky and roughly proportional
  assert(rolloutBucket("x", "ada") == rolloutBucket("x", "ada") && rolloutBucket("x", "ada") < 100);
  auto reached = reachedOf("new-checkout", 25, 2000);
  assert(reached > 400 && reached < 600, reached.to!string);
  assert(reachedOf("new-checkout", 0, 100) == 0 && reachedOf("new-checkout", 100, 100) == 100);
  share.enabled = true;
  share.percentage = 0;
  assert(!ruleMatches(share, "x", EvaluationContext("ada")));
  share.percentage = 100;
  assert(!ruleMatches(share, "x", EvaluationContext("")), "no identifier, no rollout");

  assert(compareAttribute("10", RuleOperator.greaterThan, ["9"]), "numbers compare as numbers");
  assert(compareAttribute("b", RuleOperator.greaterThan, ["A"]) && compareAttribute("Premium", RuleOperator.startsWith, ["pre"]));
  Rule notIn;
  notIn.ruleType = RuleType.attribute;
  notIn.attribute = "plan";
  notIn.operator_ = RuleOperator.notIn;
  notIn.values = ["free"];
  assert(ruleMatches(notIn, "x", EvaluationContext("a")), "a missing attribute is not in the list");
}
