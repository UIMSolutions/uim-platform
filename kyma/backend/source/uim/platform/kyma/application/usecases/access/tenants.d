/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Interactor: the tenant registry (multi tenancy). Its entries belong to the
/// provider tenant; only its administrators maintain them. Suspended tenants keep
/// their data but cannot be used; deletion removes all data of a tenant.
module uim.platform.kyma.application.usecases.access.tenants;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class ManageTenantsUseCase : IManageTenantsUseCase, ITenantDirectory {
  protected KymaRepositories repos;
  protected IKymaEventPublisher publisher;
  protected ICredentialService credentials;
  protected AccessPolicy policy;
  protected TenantId _provider;

  this(KymaRepositories repos, IKymaEventPublisher publisher, ICredentialService credentials,
      AccessPolicy policy, TenantId provider) {
    this.repos = repos;
    this.publisher = publisher;
    this.credentials = credentials;
    this.policy = policy;
    this._provider = provider;
  }

  // ── ITenantDirectory ───────────────────────────────────────────────────

  TenantId provider() {
    return _provider;
  }

  bool isProvider(TenantId tenantId) {
    return tenantId == _provider;
  }

  bool isKnown(TenantId tenantId) {
    return !find(tenantId).isNull;
  }

  bool isActive(TenantId tenantId) {
    return find(tenantId).isActive;
  }

  string nameOf(TenantId tenantId) {
    return find(tenantId).name;
  }

  TenantId[] activeTenants() {
    return repos.tenants.findByTenant(_provider).filter!(t => t.isActive).map!(t => t.target).array;
  }

  void ensure(TenantId tenantId, string name = "") {
    if (tenantId.isNull || isKnown(tenantId))
      return;
    register(tenantId, name, UserId("system"));
  }

  string bootstrap(string adminUser, string adminPassword) {
    ensure(_provider, "Provider");
    ensureRoles(_provider);
    if (repos.users.countByTenant(_provider) > 0)
      return "";
    auto password = createAdministrator(_provider, adminUser, adminPassword, UserId("system"));
    return adminPassword.length > 0 ? "" : password;
  }

  // ── IManageTenantsUseCase ──────────────────────────────────────────────

  TenantEntry[] list(KymaCaller caller) {
    authorize(caller);
    return repos.tenants.findByTenant(_provider).sort!((a, b) => a.id.value < b.id.value).array;
  }

  TenantEntry get(KymaCaller caller, TenantEntryId id) {
    authorize(caller);
    auto entry = id.isNull ? TenantEntry.init : repos.tenants.findById(_provider, id);
    if (entry.isNull)
      throw new KymaNotFoundException("Tenant '" ~ idText(id) ~ "' not found");
    return entry;
  }

  TenantEntry create(KymaCaller caller, CreateTenantRequest r, out string initialPassword) {
    authorize(caller);
    auto id = r.id.strip;
    validateAccessId("The tenant id", id);
    auto tenant = TenantId(id);
    ensureState(!isKnown(tenant), "Tenant '" ~ id ~ "' already exists");
    // check the administrator before anything is written
    auto admin = r.adminUser.strip.toLower;
    validateAccessId("The administrator name", admin);
    if (r.adminPassword.length > 0)
      validatePassword(r.adminPassword, policy.minPasswordLength, admin);

    TenantEntry entry;
    string password;
    repos.batch.run(() {
      entry = register(tenant, r.name, caller.userId);
      ensureRoles(tenant);
      if (repos.users.countByTenant(tenant) == 0)
        password = createAdministrator(tenant, admin, r.adminPassword, caller.userId);
    });
    initialPassword = password;
    publish("kyma.tenant.created", caller, entry);
    return entry;
  }

  TenantEntry rename(KymaCaller caller, TenantEntryId id, string name) {
    auto entry = get(caller, id);
    validate(name.strip.length > 0 && name.length <= 128, "The tenant name must have 1 to 128 characters");
    entry.name = name.strip;
    return change(caller, entry);
  }

  TenantEntry setStatus(KymaCaller caller, TenantEntryId id, TenantStatus status) {
    auto entry = getSubscriber(caller, id);
    if (entry.status == status)
      return entry;
    entry.status = status;
    change(caller, entry);
    publish(status == TenantStatus.active ? "kyma.tenant.activated" : "kyma.tenant.suspended", caller, entry);
    return entry;
  }

  void remove(KymaCaller caller, TenantEntryId id) {
    auto entry = getSubscriber(caller, id);
    ensureState(entry.status == TenantStatus.suspended, "Suspend the tenant before deleting it");
    auto t = entry.target;
    repos.batch.run(() {
      clear(repos.serviceBindings, t);
      clear(repos.serviceInstances, t);
      clear(repos.subscriptions, t);
      clear(repos.apiRules, t);
      clear(repos.functions, t);
      clear(repos.applications, t);
      clear(repos.modules, t);
      clear(repos.namespaces, t);
      clear(repos.environments, t);
      clear(repos.notifications, t);
      clear(repos.files, t);
      clear(repos.users, t);
      clear(repos.roles, t);
      repos.tenants.remove(entry);
    });
    repos.fileContents.removeTenant(t);
    publish("kyma.tenant.deleted", caller, entry);
  }

  // ── helpers ────────────────────────────────────────────────────────────

  private static void clear(TRepo)(TRepo repo, TenantId tenantId) {
    auto entities = repo.findByTenant(tenantId);
    if (entities.length > 0)
      repo.remove(entities);
  }

  protected void authorize(KymaCaller caller) {
    caller.require(tenantAdminScope);
    if (caller.tenantId != _provider)
      throw new KymaForbiddenException("Only the provider tenant maintains tenants");
  }

  protected TenantEntry find(TenantId tenantId) {
    return tenantId.isNull ? TenantEntry.init : repos.tenants.findById(_provider, TenantEntryId(tenantId.value));
  }

  protected TenantEntry getSubscriber(KymaCaller caller, TenantEntryId id) {
    auto entry = get(caller, id);
    if (entry.target == _provider)
      throw new KymaConflictException("The provider tenant can neither be suspended nor deleted")
        .withCode("ProviderTenant");
    return entry;
  }

  protected TenantEntry register(TenantId tenantId, string name, UserId actor) {
    auto entry = TenantEntry(_provider, TenantEntryId(tenantId.value), actor);
    entry.name = name.strip.length > 0 ? name.strip : tenantId.value;
    repos.tenants.save(entry);
    return entry;
  }

  protected TenantEntry change(KymaCaller caller, TenantEntry entry) {
    entry.update(caller.userId);
    repos.tenants.update(entry);
    return entry;
  }

  protected void ensureRoles(TenantId tenantId) {
    foreach (d; builtInRoles) {
      if (repos.roles.existsById(tenantId, RoleId(d.id)))
        continue;
      auto role = KymaRole(tenantId, RoleId(d.id), UserId("system"));
      role.name = d.id;
      role.description = d.description;
      role.scopes = d.scopes;
      role.builtIn = true;
      repos.roles.save(role);
    }
  }

  protected string createAdministrator(TenantId tenantId, string name, string password, UserId actor) {
    UserSpec spec;
    spec.displayName = "Administrator";
    spec.roles = [administratorRole];
    string initial;
    new ManageUsersUseCase(repos, publisher, this, credentials, policy)
      .create(KymaCaller.system(tenantId, actor), name, spec, password, initial);
    return initial;
  }

  protected void publish(string topic, KymaCaller caller, TenantEntry entry) {
    publisher.publish(topic, Json.emptyObject
        .set("tenantId", idText(_provider))
        .set("actor", idText(caller.userId))
        .set("id", entry.id.value)
        .set("name", entry.name));
  }
}
