/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain and switch the extensions of the instances.
module uim.platform.postgres.application.usecases.extensions;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManageExtensionsUseCase : LifecycleInteractor!(DatabaseExtension, DatabaseExtensionId, ExtensionInput), IManageExtensions {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(DatabaseExtension, DatabaseExtensionId) store() {
    return repos.extensions;
  }

  protected override string term() {
    return "extension";
  }

  protected override string[] immutableAttributes() {
    return ["instanceId", "extensionName"];
  }

  protected override string labelOf(const DatabaseExtension e) {
    return e.extensionName;
  }

  protected override void entering(TenantId t, ref DatabaseExtension e, ExtensionStatus to) {
    if (to != ExtensionStatus.failed)
      activeInstanceOf(t, e.instanceId.value);
  }

  protected override void beforeSave(TenantId t, ref DatabaseExtension e, bool creating, const string[] changed,
    const Caller caller) {
    if (repos.extensions.findByReference(t, "instanceId", e.instanceId.value)
      .any!(x => x.id != e.id && sameName(x.extensionName, e.extensionName)))
      throw PostgresException.conflict("rule.nameExists", "@term.extension", e.extensionName);
  }

  DatabaseExtension enable(TenantId t, DatabaseExtensionId id, const Caller caller) {
    return switchTo(t, id, ExtensionStatus.enabled, "enabled", operateScope, caller);
  }

  DatabaseExtension disable(TenantId t, DatabaseExtensionId id, const Caller caller) {
    return switchTo(t, id, ExtensionStatus.disabled, "disabled", operateScope, caller);
  }
}
