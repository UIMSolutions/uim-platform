/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.customer_identity.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// The numeric members of CidStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!CidStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class CidStatisticsService : ICidStatisticsService {
  protected CidRepositories repos;
  protected IClock clock;
  protected CidPolicy policy;

  this(CidRepositories repos, IClock clock, CidPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  CidStatistics compute(TenantId t) {
    CidStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    long verified;
    auto customers = repos.customers.findAll(t);
    foreach (c; customers) {
      s.customers++;
      final switch (c.status) {
      case CustomerStatus.active:
        if (c.isTemporarilyLockedAt(now))
          s.lockedCustomers++;
        else
          s.activeCustomers++;
        break;
      case CustomerStatus.pending:
        s.pendingCustomers++;
        break;
      case CustomerStatus.locked:
        s.lockedCustomers++;
        break;
      case CustomerStatus.disabled:
        s.disabledCustomers++;
        break;
      }
      if (c.emailVerified)
        verified++;
    }
    s.verifiedPercent = s.customers ? verified * 100 / s.customers : 0;
    s.registrationsLast24h = repos.customers.countSince(t, since);
    foreach (e; repos.events.findSince(t, since)) {
      if (e.action == CustomerAction.loginSucceeded)
        s.loginsLast24h++;
      else if (e.action == CustomerAction.loginFailed)
        s.failedLoginsLast24h++;
    }
    foreach (x; repos.sessions.findAll(t))
      if (x.isActiveAt(now))
        s.activeSessions++;
    s.socialIdentities = repos.identities.countAll(t);
    auto statements = repos.statements.findAll(t);
    s.consentStatements = statements.length;
    ConsentRecord[][string] byCustomer;
    foreach (r; repos.consents.findAll(t)) {
      if (r.status == ConsentStatus.granted)
        s.grantedConsents++;
      else
        s.withdrawnConsents++;
      byCustomer[r.customerId.value] ~= r;
    }
    if (statements.any!(x => x.required && x.active))
      foreach (c; customers)
        if (pendingConsents(statements, byCustomer.get(c.id.value, null), now).length)
          s.pendingConsents++;
    foreach (p; repos.providers.findAll(t)) {
      s.identityProviders++;
      if (p.isActive)
        s.activeIdentityProviders++;
    }
    foreach (x; repos.screenSets.findAll(t)) {
      s.screenSets++;
      if (x.isPublished)
        s.publishedScreenSets++;
    }
    s.applications = repos.accounts.countAll(t);
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        auto q = entry.quota;
        s.customerQuota = q.customers;
        s.identityProviderQuota = q.identityProviders;
        s.applicationQuota = q.applications;
      }
    } else
      foreach (e; repos.tenants.findAll(provider)) {
        s.tenants++;
        if (!e.isActive)
          s.suspendedTenants++;
      }
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    foreach (e; repos.logs.findSince(t, since))
      if (e.category == LogCategory.configuration || e.category == LogCategory.operation)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 31 && statisticNames[0] == "customers");
}
