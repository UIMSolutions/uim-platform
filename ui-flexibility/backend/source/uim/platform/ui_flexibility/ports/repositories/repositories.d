/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.ui_flexibility.ports.repositories.repositories;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

interface IApplicationRepository : IFlxRepository!(FlexApplication, FlexApplicationId) {
}

interface IChangeRepository : IFlxRepository!(FlexChange, FlexChangeId) {
}

interface IVariantRepository : IFlxRepository!(FlexVariant, FlexVariantId) {
}

interface IVersionRepository : IFlxRepository!(FlexVersion, FlexVersionId) {
}

interface IPersonalizationRepository : IFlxRepository!(FlexPersonalization, FlexPersonalizationId) {
}

interface IRoleRepository : IFlxRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IFlxRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IFlxRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct FlxRepositories {
  IApplicationRepository applications;
  IChangeRepository changes;
  IVariantRepository variants;
  IVersionRepository versions;
  IPersonalizationRepository personalizations;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
