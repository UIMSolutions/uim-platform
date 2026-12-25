/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Multi tenancy: the registry of the tenants, kept in the provider tenant.
///   create  onboards a tenant (built-in roles, first administrator)
///   update  changes plan and limits; status "suspended" locks everybody out
///   remove  offboards the tenant and deletes all of its data
module uim.platform.agentry.application.usecases.manage.tenants;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageTenantsUseCase : ResourceUseCase!TenantEntry, IManageTenants {
  protected TenantId provider;
  protected IAccess access;
  protected IAgentryEventPublisher events;
  protected void delegate(TenantId) @safe purge;
  protected size_t minPasswordLength;
  /// False if users are managed elsewhere (XSUAA): no administrator is created.
  protected bool localUsers;

  this(IEntityRepository!TenantEntry repo, TenantId provider, IAgentryEventPublisher events,
    void delegate(TenantId) @safe purge, size_t minPasswordLength, bool localUsers) {
    super(repo);
    this.provider = provider;
    this.events = events;
    this.purge = purge;
    this.minPasswordLength = minPasswordLength;
    this.localUsers = localUsers;
  }

  /// Set after construction: access needs the tenant directory itself.
  void accessPort(IAccess access) {
    this.access = access;
  }

  protected override string label() {
    return "Tenant";
  }

  protected override void authorize(TenantId tenantId) {
    if (!isProvider(tenantId))
      throw new AccessDeniedException("Tenants are managed in the provider tenant");
  }

  override UsecaseResult create(TenantEntry draft, UserId by) {
    if (draft.id.isNull || !isValidKey(draft.id.value))
      return invalid("the id may contain letters, digits and . _ @ - (at most 64 characters)");
    if (draft.id.value == provider.idText)
      return conflict("'" ~ provider.idText ~ "' is the provider tenant");
    return super.create(draft, by);
  }

  protected override void prepare(ref TenantEntry next, const TenantEntry previous, UserId by, ref string[] errors) {
    if (next.name.strip.length == 0)
      errors ~= "name is required";
    if (next.contactEmail.length && !AgentryValidator.isEmail(next.contactEmail))
      errors ~= "contactEmail is not a valid e-mail address";
    if (next.maxApplications < 0 || next.maxDevices < 0 || next.maxUsers < 0)
      errors ~= "limits must not be negative (0 = limit of the plan)";
    if (previous.isNull && localUsers) {
      next.adminUser = normalizeUserName(next.adminUser.length ? next.adminUser : "admin");
      if (!isValidKey(next.adminUser))
        errors ~= "adminUser may contain letters, digits and . _ @ -";
      auto problem = passwordProblem(next.adminPassword, next.adminUser, minPasswordLength);
      if (problem.length)
        errors ~= "adminPassword: " ~ problem;
    }
  }

  protected override void afterSave(const TenantEntry entity, bool created, UserId by) {
    if (created && localUsers && access !is null)
      access.bootstrapTenant(TenantId(entity.id.value), entity.adminUser, entity.adminPassword, entity.contactEmail, true);
    if (!created && entity.status == TenantStatus.suspended)
      events.publish(AgentryTopics.tenantSuspended, Json.emptyObject.set("tenantId", provider.idText)
          .set("id", entity.id.value).set("subject", entity.name));
  }

  protected override void beforeRemove(const TenantEntry entity, UserId by) {
    purge(TenantId(entity.id.value));
  }

  // ── ITenantDirectory ───────────────────────────────────────────────────
  bool isProvider(TenantId tenantId) {
    return tenantId == provider;
  }

  bool isActive(TenantId tenantId) {
    auto e = entryOf(tenantId);
    return e.isNull || e.status == TenantStatus.active;
  }

  TenantQuota quotaOf(TenantId tenantId) {
    auto e = entryOf(tenantId);
    return e.isNull ? TenantQuota.init : e.quota;
  }

  string[] activeTenants() {
    return [provider.idText] ~ repo.findByTenant(provider).filter!(e => e.status == TenantStatus.active)
      .map!(e => e.id.value).array;
  }

  protected TenantEntry entryOf(TenantId tenantId) {
    return tenantId.isNull ? TenantEntry.init : repo.findById(provider, TenantEntryId(tenantId.value));
  }
}
