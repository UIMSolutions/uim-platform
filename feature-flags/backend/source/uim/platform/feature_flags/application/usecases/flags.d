/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The flag management: service instances, flags and targeting rules
/// (Configure; switching flags on and off, archiving and restoring: Toggle).
///
/// Instance names are unique per tenant, flag names per instance (both
/// case insensitive). The instance, name and type of a flag are fixed after
/// its creation; an archived flag cannot be changed until it is restored.
/// Rules serve variations of their flag: a variation served by a rule
/// cannot be removed. Deleting an instance removes its flags, deleting a
/// flag its rules. Live evaluation counters (not yet written by the
/// housekeeping) are added by withPending.
module uim.platform.feature_flags.application.usecases.flags;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

class ManageInstancesUseCase : ResourceInteractor!(Instance, InstanceId, InstanceInput), IManageInstances {
  this(FflRepositories repos, IClock clock, IAuditTrail audit, IFflUnitOfWork unitOfWork, FflPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IFflRepository!(Instance, InstanceId) store() {
    return repos.instances;
  }

  protected override string term() {
    return "instance";
  }

  protected override string eventPrefix() {
    return "instance";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override InstanceInput toInput(const Instance e) {
    return InstanceInput(e.name, e.description, cast(string) e.environment, e.labels.dup);
  }

  protected override void fromInput(TenantId t, ref Instance e, InstanceInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.environment = parseDomainEnumOr!InstanceEnvironment(i.environment, InstanceEnvironment.development, "environment");
    e.labels = cleanList(i.labels);
  }

  protected override void beforeSave(TenantId t, ref Instance e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.instances.findAll(t), e, "instance");
  }

  /// The flags and their rules go with the instance.
  protected override Json beforeRemove(TenantId t, const Instance e, const Caller caller) {
    auto rules = repos.rules.removeByReference(t, "instanceId", e.id.value);
    auto flags = repos.flags.removeByReference(t, "instanceId", e.id.value);
    return Json(["flags": Json(flags), "rules": Json(rules)]);
  }
}

class ManageFlagsUseCase : ResourceInteractor!(FeatureFlag, FlagId, FlagInput), IManageFlags {
  protected IEvaluationCounter counter;

  this(FflRepositories repos, IClock clock, IAuditTrail audit, IFflUnitOfWork unitOfWork, FflPolicy policy,
    IEvaluationCounter counter) {
    super(repos, clock, audit, unitOfWork, policy);
    this.counter = counter;
  }

  protected override IFflRepository!(FeatureFlag, FlagId) store() {
    return repos.flags;
  }

  protected override string term() {
    return "flag";
  }

  protected override string eventPrefix() {
    return "flag";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["instanceId", "name", "type_"];
  }

  protected override FlagInput toInput(const FeatureFlag e) {
    return FlagInput(e.instanceId.value, e.name, e.description, cast(string) e.type_, cast(string) e.state,
      e.variations.dup, e.defaultVariation, e.offVariation, validityText(e.expiresAt, true), e.owner, e.labels.dup);
  }

  protected override void fromInput(TenantId t, ref FeatureFlag e, FlagInput i, bool creating, const Caller caller) {
    e.instanceId = InstanceId(i.instanceId.strip);
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.type_ = parseDomainEnumOr!FlagType(i.type_, FlagType.boolean, "type");
    e.state = parseDomainEnumOr!FlagState(i.state, FlagState.disabled, "state");
    auto values = cleanList(i.variations);
    e.variations = values.length ? values.map!(v => canonicalVariation(e.type_, v)).array : defaultVariations(e.type_);
    e.defaultVariation = i.defaultVariation.strip.length ? canonicalVariation(e.type_, i.defaultVariation)
      : (e.type_ == FlagType.boolean ? "true" : e.variations[0]);
    e.offVariation = i.offVariation.strip.length ? canonicalVariation(e.type_, i.offVariation)
      : (e.type_ == FlagType.boolean ? "false" : e.variations[$ - 1]);
    e.expiresAt = validityTime(i.expiresAt, "expiresAt", true);
    e.owner = i.owner.strip;
    e.labels = cleanList(i.labels);
  }

  protected override void beforeSave(TenantId t, ref FeatureFlag e, bool creating, const string[] changed,
    const Caller caller) {
    auto instance = instanceOf(t, e.instanceId.value);
    requireUniqueFlagName(t, instance, e);
    if (!creating && changed.canFind("variations"))
      foreach (r; repos.rules.findByReference(t, "flagId", e.id.value))
        if (!e.hasVariation(r.variation))
          throw FflException.ruleViolation("rule.variationInUse", r.variation, r.name);
  }

  protected void requireUniqueFlagName(TenantId t, const Instance instance, const FeatureFlag e) {
    import std.uni : icmp;

    foreach (o; repos.flags.findByReference(t, "instanceId", instance.id.value))
      if (o.id != e.id && icmp(o.name, e.name) == 0)
        throw FflException.conflict("rule.flagNameExists", instance.name, e.name);
  }

  protected override Json beforeRemove(TenantId t, const FeatureFlag e, const Caller caller) {
    return Json(["rules": Json(repos.rules.removeByReference(t, "flagId", e.id.value))]);
  }

  /// Archived flags are read only (restore them with setState).
  override FeatureFlag update(UpdateCommand!FlagInput c) {
    auto current = get(c.tenantId, FlagId(c.id), c.caller);
    if (current.isArchived)
      throw FflException.ruleViolation("rule.flagArchived", current.name);
    return super.update(c);
  }

  FeatureFlag setState(TenantId t, FlagId id, string state, const Caller caller) {
    caller.require(toggleScope);
    auto e = get(t, id, caller);
    auto text = state.strip;
    auto restore = text == "restore";
    auto to = restore ? FlagState.disabled : parseDomainEnum!FlagState(text, "state");
    if (restore && !e.isArchived)
      throw FflException.ruleViolation("rule.flagNotArchived", e.name);
    if (e.state == to)
      return e;
    auto restored = e.isArchived;
    e.state = to;
    stampUpdated(e, caller.user, now);
    repos.flags.save(e);
    emit(restored ? "flag.restored" : "flag." ~ cast(string) to, t, caller.user, id.value, Json([
        "name": Json(e.name), "instance": Json(e.instanceId.value)
      ]));
    return e;
  }

  FeatureFlag copy(TenantId t, FlagId id, InstanceId target, const Caller caller) {
    caller.require(configureScope);
    auto source = get(t, id, caller);
    auto instance = instanceOf(t, target.value);
    if (instance.id == source.instanceId)
      throw FflException.ruleViolation("rule.copySameInstance");
    auto copied = source;
    stampCreated!(FeatureFlag, FlagId)(copied, t, caller.user, newResourceId(), nextTime);
    copied.instanceId = instance.id;
    copied.state = FlagState.disabled; // switched on deliberately in the target
    copied.evaluationCount = 0;
    copied.lastEvaluatedAt = 0;
    requireUniqueFlagName(t, instance, copied);
    copied.validate();
    auto rules = repos.rules.findByReference(t, "flagId", source.id.value);
    batch(() {
      repos.flags.save(copied);
      foreach (r; rules) {
        auto rc = r;
        stampCreated!(Rule, RuleId)(rc, t, caller.user, newResourceId(), nextTime);
        rc.flagId = copied.id;
        rc.instanceId = instance.id;
        rc.matchedCount = 0;
        rc.lastMatchedAt = 0;
        repos.rules.save(rc);
      }
    });
    emit("flag.copied", t, caller.user, copied.id.value, Json([
        "from": Json(source.id.value), "instance": Json(instance.id.value), "rules": Json(rules.length)
      ]));
    return copied;
  }

  FeatureFlag[] listOf(TenantId t, InstanceId instance, const Caller caller) {
    caller.require(readScope);
    instanceOf(t, instance.value);
    return repos.flags.findByReference(t, "instanceId", instance.value);
  }

  override FeatureFlag get(TenantId t, FlagId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override FeatureFlag[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  /// The flags with the evaluations counted since the last housekeeping.
  FeatureFlag[] withPending(TenantId t, FeatureFlag[] flags) {
    foreach (ref f; flags) {
      auto tally = counter.pending(t, f.id.value);
      f.evaluationCount += tally.count;
      if (tally.lastAt > f.lastEvaluatedAt)
        f.lastEvaluatedAt = tally.lastAt;
    }
    return flags;
  }
}

class ManageRulesUseCase : ResourceInteractor!(Rule, RuleId, RuleInput), IManageRules {
  protected IEvaluationCounter counter;

  this(FflRepositories repos, IClock clock, IAuditTrail audit, IFflUnitOfWork unitOfWork, FflPolicy policy,
    IEvaluationCounter counter) {
    super(repos, clock, audit, unitOfWork, policy);
    this.counter = counter;
  }

  protected override IFflRepository!(Rule, RuleId) store() {
    return repos.rules;
  }

  protected override string term() {
    return "rule";
  }

  protected override string eventPrefix() {
    return "rule";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["flagId"];
  }

  protected override RuleInput toInput(const Rule e) {
    return RuleInput(e.flagId.value, e.name, e.description, cast(string) e.ruleType, e.priority, e.enabled,
      e.variation, e.identifiers.dup, e.percentage, e.attribute, cast(string) e.operator_, e.values.dup);
  }

  protected override void fromInput(TenantId t, ref Rule e, RuleInput i, bool creating, const Caller caller) {
    auto flag = flagOf(t, i.flagId);
    e.flagId = flag.id;
    e.instanceId = flag.instanceId;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.ruleType = parseDomainEnumOr!RuleType(i.ruleType, RuleType.identifiers, "ruleType");
    e.priority = i.priority;
    e.enabled = i.enabled;
    e.variation = i.variation.strip.length ? canonicalVariation(flag.type_, i.variation) : "";
    // only the members of the rule type are kept
    e.identifiers = e.ruleType == RuleType.identifiers ? cleanList(i.identifiers) : null;
    e.percentage = e.ruleType == RuleType.percentage ? i.percentage : 0;
    e.attribute = e.ruleType == RuleType.attribute ? i.attribute.strip : "";
    e.operator_ = e.ruleType == RuleType.attribute
      ? parseDomainEnumOr!RuleOperator(i.operator_, RuleOperator.equals, "operator") : RuleOperator.equals;
    e.values = e.ruleType == RuleType.attribute ? cleanList(i.values) : null;
  }

  protected override void beforeSave(TenantId t, ref Rule e, bool creating, const string[] changed,
    const Caller caller) {
    auto flag = flagOf(t, e.flagId.value);
    if (flag.isArchived)
      throw FflException.ruleViolation("rule.flagArchived", flag.name);
    if (!flag.hasVariation(e.variation))
      throw FflException.invalid("error.unknownVariation", "@field.variation", e.variation);
  }

  override Rule get(TenantId t, RuleId id, const Caller caller) {
    caller.require(readScope);
    return super.get(t, id, caller);
  }

  override Rule[] list(TenantId t, const Caller caller) {
    caller.require(readScope);
    return super.list(t, caller);
  }

  /// Priority, then creation order (disabled rules included).
  Rule[] listOf(TenantId t, FlagId flag, const Caller caller) {
    caller.require(readScope);
    flagOf(t, flag.value);
    auto rules = repos.rules.findByReference(t, "flagId", flag.value);
    rules.sort!((a, b) => a.priority != b.priority ? a.priority < b.priority : a.createdAt < b.createdAt);
    return rules;
  }

  /// The rules with the matches counted since the last housekeeping.
  Rule[] withPending(TenantId t, Rule[] rules) {
    EvaluationTally[string] tallies;
    foreach (ref r; rules) {
      auto key = r.flagId.value;
      if (key !in tallies)
        tallies[key] = counter.pending(t, key);
      auto tally = tallies[key];
      r.matchedCount += tally.ruleMatches.get(r.id.value, 0);
      auto last = tally.ruleLastAt.get(r.id.value, 0);
      if (last > r.lastMatchedAt)
        r.lastMatchedAt = last;
    }
    return rules;
  }
}
