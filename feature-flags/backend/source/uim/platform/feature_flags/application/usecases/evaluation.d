/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The evaluation API of the applications (Evaluate): which variation does
/// a flag serve to a context? Reads flags and rules, decides with the pure
/// domain service (domain.services.evaluation) and counts the evaluation in
/// memory (IEvaluationCounter) — evaluating never writes to the storage.
module uim.platform.feature_flags.application.usecases.evaluation;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

class EvaluateFlagsUseCase : FflInteractor, IEvaluateFlags {
  protected IEvaluationCounter counter;

  this(FflRepositories repos, IClock clock, IAuditTrail audit, IFflUnitOfWork unitOfWork, FflPolicy policy,
    IEvaluationCounter counter) {
    super(repos, clock, audit, unitOfWork, policy);
    this.counter = counter;
  }

  EvaluationResult evaluate(TenantId t, InstanceId instance, string flagName, const EvaluationContext ctx,
    const Caller caller) {
    caller.require(evaluateScope);
    instanceOf(t, instance.value);
    auto name = flagName.strip;
    auto flag = repos.flags.findByName(t, instance, name);
    if (flag.isNull)
      return unknown(instance, name, ctx);
    auto rules = flag.isEnabled ? repos.rules.findByReference(t, "flagId", flag.id.value) : null;
    return decide(t, flag, rules, ctx);
  }

  EvaluationResult[] evaluateAll(TenantId t, InstanceId instance, const string[] flagNames,
    const EvaluationContext ctx, const Caller caller) {
    caller.require(evaluateScope);
    instanceOf(t, instance.value);
    auto names = cleanList(flagNames);
    if (names.length > policy.maxEvaluationBatch)
      throw FflException.invalid("error.tooManyFlags", policy.maxEvaluationBatch.to!string);
    FeatureFlag[string] byName;
    foreach (f; repos.flags.findByReference(t, "instanceId", instance.value))
      byName[f.name] = f;
    // the rules of the instance, loaded once and grouped by flag
    Rule[][string] rulesOf;
    foreach (r; repos.rules.findByReference(t, "instanceId", instance.value))
      rulesOf[r.flagId.value] ~= r;
    EvaluationResult[] results;
    if (names.length == 0) {
      foreach (name; byName.keys.sort) {
        auto f = byName[name];
        if (!f.isArchived)
          results ~= decide(t, f, rulesOf.get(f.id.value, null), ctx);
      }
      return results;
    }
    foreach (name; names) {
      auto f = name in byName;
      results ~= f is null ? unknown(instance, name, ctx) : decide(t, *f, rulesOf.get(f.id.value, null), ctx);
    }
    return results;
  }

  protected EvaluationResult decide(TenantId t, const FeatureFlag flag, const Rule[] rules, const EvaluationContext ctx) {
    auto o = evaluateFlag(flag, rules, ctx);
    counter.record(t, flag.id.value, o.ruleId.value, now);
    return EvaluationResult(flag.id.value, flag.name, flag.instanceId.value, flag.type_, o.variation, o.reason,
      o.ruleId.value, o.ruleName, ctx.identifier);
  }

  protected static EvaluationResult unknown(InstanceId instance, string name, const EvaluationContext ctx) {
    EvaluationResult r;
    r.flagName = name;
    r.instanceId = instance.value;
    r.reason = EvaluationReason.notFound;
    r.identifier = ctx.identifier;
    return r;
  }
}
