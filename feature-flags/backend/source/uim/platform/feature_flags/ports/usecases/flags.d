/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the flag management (service instances, flags,
/// rules), of the evaluation and of the housekeeping.
module uim.platform.feature_flags.ports.usecases.flags;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// Service instances (Configure). Deleting one removes its flags and rules.
interface IManageInstances : IManageResource!(Instance, InstanceId, InstanceInput) {
}

interface IManageFlags : IManageResource!(FeatureFlag, FlagId, FlagInput) {
  /// enabled | disabled | archived; "restore" of an archived flag → disabled (Toggle).
  FeatureFlag setState(TenantId t, FlagId id, string state, const Caller caller);
  /// Copy a flag with its rules into another instance (disabled; Configure).
  FeatureFlag copy(TenantId t, FlagId id, InstanceId target, const Caller caller);
  /// The flags of an instance.
  FeatureFlag[] listOf(TenantId t, InstanceId instance, const Caller caller);
  /// The flags with the evaluations counted since the last housekeeping.
  FeatureFlag[] withPending(TenantId t, FeatureFlag[] flags);
}

/// Targeting rules (Configure).
interface IManageRules : IManageResource!(Rule, RuleId, RuleInput) {
  /// The rules of a flag in evaluation order (enabled first by priority).
  Rule[] listOf(TenantId t, FlagId flag, const Caller caller);
  /// The rules with the matches counted since the last housekeeping.
  Rule[] withPending(TenantId t, Rule[] rules);
}

/// The evaluation API of the applications (Evaluate).
interface IEvaluateFlags {
  /// Evaluate one flag of an instance by its name; unknown flags answer
  /// reason "notFound" with an empty variation (applications use their default).
  EvaluationResult evaluate(TenantId t, InstanceId instance, string flagName, const EvaluationContext ctx,
    const Caller caller);
  /// Evaluate several flags (names) or all flags (no names) of an instance.
  EvaluationResult[] evaluateAll(TenantId t, InstanceId instance, const string[] flagNames,
    const EvaluationContext ctx, const Caller caller);
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Write the counted evaluations to flags and rules and purge the audit
  /// log beyond its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
