/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.feature_flags.ports.repositories.repositories;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

interface IInstanceRepository : IFflRepository!(Instance, InstanceId) {
}

/// Flags reference their instance ("instanceId").
interface IFlagRepository : IFflRepository!(FeatureFlag, FlagId) {
  /// The flag of the name in the instance, or FeatureFlag.init (isNull).
  FeatureFlag findByName(TenantId t, InstanceId instance, string name);
}

/// Rules reference their flag ("flagId") and its instance ("instanceId").
interface IRuleRepository : IFflRepository!(Rule, RuleId) {
}

interface IRoleRepository : IFflRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IFflRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IFflRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct FflRepositories {
  IInstanceRepository instances;
  IFlagRepository flags;
  IRuleRepository rules;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
