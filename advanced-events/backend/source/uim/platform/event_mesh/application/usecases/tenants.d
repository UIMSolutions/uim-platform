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
///   offboard  delete the entry: every record and file of the tenant is removed
///
/// The provider tenant itself is never registered.
module uim.platform.event_mesh.application.usecases.tenants;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

class ManageTenantsUseCase : ResourceInteractor!(TenantEntry, TenantEntryId, TenantInput), IManageTenants {
  protected IManageRoles roles;
  protected IManageUsers users;
  protected IFileStorage files; /// offboarding removes the stored files too (null: none)

  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy,
    IManageRoles roles, IManageUsers users, IFileStorage files = null) {
    super(repos, clock, audit, unitOfWork, policy);
    this.roles = roles;
    this.users = users;
    this.files = files;
  }

  protected override IEventMeshRepository!(TenantEntry, TenantEntryId) store() {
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
    return inputOf!TenantInput(e);
  }

  protected override void fromInput(TenantId t, ref TenantEntry e, TenantInput i, bool creating, const Caller caller) {
    copyInput(i, e);
    if (e.name.length == 0)
      e.name = e.id.value;
    if (e.adminUser.length == 0)
      e.adminUser = "admin";
    if (creating) {
      if (e.id.value == policy.providerTenant)
        throw EventMeshException.ruleViolation("rule.providerTenant", policy.providerTenant);
      requirePasswordStrength(i.adminPassword, policy.minPasswordLength);
      pendingPassword = i.adminPassword;
    }
  }

  private string pendingPassword; /// adminPassword of the entry being created (never stored)

  protected void requireProvider(TenantId t, const Caller caller) {
    caller.require(adminScope);
    if (t.value != policy.providerTenant)
      throw EventMeshException.forbidden("rule.providerOnly", policy.providerTenant);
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

  /// Offboarding removes every record of the tenant.
  protected override Json beforeRemove(TenantId t, const TenantEntry e, const Caller caller) {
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
    auto e = tenantEntryOf(t);
    return e.isNull || e.isActive;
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
