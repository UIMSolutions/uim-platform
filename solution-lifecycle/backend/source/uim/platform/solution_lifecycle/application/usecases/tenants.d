/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Multi tenancy: the tenant registry, kept in the provider tenant and
/// maintained by its administrators (Admin).
///
///   onboard   create an entry: the tenant gets the built-in roles and its
///             first administrator (adminUser / adminPassword)
///   change    name, plan, quotas; status suspended locks the tenant out
///             (login and every call), active resumes it
///   offboard  delete the entry: every record of the tenant is removed
///
/// The provider tenant itself is never registered.
module uim.platform.solution_lifecycle.application.usecases.tenants;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class ManageTenantsUseCase : ResourceInteractor!(TenantEntry, TenantEntryId, TenantInput), IManageTenants {
  protected IManageRoles roles;
  protected IManageUsers users;
  protected IFileStorage files; /// offboarding removes the stored files too (null: none)

  this(SolutionLifecycleRepositories repos, IClock clock, IAuditTrail audit, ISolutionLifecycleUnitOfWork unitOfWork, SolutionLifecyclePolicy policy,
    IManageRoles roles, IManageUsers users, IFileStorage files = null) {
    super(repos, clock, audit, unitOfWork, policy);
    this.roles = roles;
    this.users = users;
    this.files = files;
  }

  protected override ISolutionLifecycleRepository!(TenantEntry, TenantEntryId) store() {
    return repos.tenants;
  }

  protected override string term() {
    return "tenant";
  }

  protected override string eventPrefix() {
    return "tenant";
  }

  protected override string writeScope() {
    return adminScope;
  }

  protected override string[] immutableAttributes() {
    return ["adminUser", "adminPassword"];
  }

  protected override TenantInput toInput(const TenantEntry e) {
    return TenantInput(e.name, e.description, cast(string) e.plan, cast(string) e.status, e.adminUser, "",
      e.contactEmail, e.maxSolutions, e.maxSubscriptions, e.maxUsers);
  }

  protected override void fromInput(TenantId t, ref TenantEntry e, TenantInput i, bool creating, const Caller caller) {
    e.name = i.name.strip.length ? i.name.strip : e.id.value;
    e.description = i.description.strip;
    e.plan = parseDomainEnumOr!TenantPlan(i.plan, TenantPlan.standard, "plan");
    e.status = parseDomainEnumOr!TenantStatus(i.status, TenantStatus.active, "status");
    e.adminUser = i.adminUser.strip.length ? i.adminUser.strip : "admin";
    e.contactEmail = i.contactEmail.strip;
    e.maxSolutions = i.maxSolutions;
    e.maxSubscriptions = i.maxSubscriptions;
    e.maxUsers = i.maxUsers;
    if (creating) {
      if (e.id.value == policy.providerTenant)
        throw SolutionLifecycleException.ruleViolation("rule.providerTenant", policy.providerTenant);
      requirePasswordStrength(i.adminPassword, policy.minPasswordLength);
      pendingPassword = i.adminPassword;
    }
  }

  private string pendingPassword; /// adminPassword of the entry being created (never stored)

  protected void requireProvider(TenantId t, const Caller caller) {
    caller.require(adminScope);
    if (t.value != policy.providerTenant)
      throw SolutionLifecycleException.forbidden("rule.providerOnly", policy.providerTenant);
  }

  /// Onboarding: built-in roles and the first administrator.
  protected override void afterCreate(TenantId t, ref TenantEntry e, const Caller caller) {
    auto tenant = TenantId(e.id.value);
    roles.ensureBuiltInRoles(tenant);
    auto password = pendingPassword;
    pendingPassword = "";
    if (users.listUsers(tenant).length > 0)
      return;
    CreateUserRequest r;
    r.tenantId = tenant;
    r.actor = caller.user;
    r.id = e.adminUser;
    r.displayName = "Administrator";
    r.email = e.contactEmail;
    r.password = password;
    r.roles = [administratorRole];
    users.createUser(r);
  }

  protected override void beforeSave(TenantId t, ref TenantEntry e, bool creating, const string[] changed,
    const Caller caller) {
    if (!creating && changed.canFind("status"))
      emit(e.isActive ? "tenant.resumed" : "tenant.suspended", t, caller.user, e.id.value);
  }

  /// Offboarding removes every record of the tenant; refused while other
  /// tenants are subscribed to its solutions.
  protected override Json beforeRemove(TenantId t, const TenantEntry e, const Caller caller) {
    auto users = subscriptionsOf(TenantId(e.id.value)).length;
    if (users > 0)
      throw SolutionLifecycleException.ruleViolation("rule.tenantProvides", e.id.value, users.to!string);
    auto records = repos.tenants.purgeTenant(TenantId(e.id.value));
    if (files !is null)
      records += files.removeTenant(TenantId(e.id.value));
    emit("tenant.offboarded", t, caller.user, e.id.value, Json(["records": Json(records)]));
    return Json(["records": Json(records)]);
  }

  override TenantEntry create(CreateCommand!TenantInput c) {
    requireProvider(c.tenantId, c.caller);
    requireText(c.id, "tenant");
    return super.create(c);
  }

  override TenantEntry update(UpdateCommand!TenantInput c) {
    requireProvider(c.tenantId, c.caller);
    return super.update(c);
  }

  override TenantEntry get(TenantId t, TenantEntryId id, const Caller caller) {
    requireProvider(t, caller);
    return super.get(t, id, caller);
  }

  override TenantEntry[] list(TenantId t, const Caller caller) {
    requireProvider(t, caller);
    return super.list(t, caller);
  }

  override void remove(TenantId t, TenantEntryId id, const Caller caller) {
    requireProvider(t, caller);
    super.remove(t, id, caller);
  }

  TenantEntry entryOf(TenantId t) {
    return tenantEntryOf(t);
  }

  bool isActive(TenantId t) {
    return isUsable(t);
  }

  TenantQuota quotaOf(TenantId t) {
    return tenantQuotaOf(t);
  }

  string[] activeTenants() {
    return repos.tenants.findAll(provider).filter!(e => e.isActive).map!(e => e.id.value).array;
  }

  TenantId provider() {
    return TenantId(policy.providerTenant);
  }
}
