/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.customer_identity.ports.services.statistics;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct CidStatistics {
  TenantId tenantId;
  long customers;
  long activeCustomers;
  long pendingCustomers;
  long lockedCustomers; /// locked or temporarily locked
  long disabledCustomers;
  long verifiedPercent; /// customers with a verified e-mail address
  long registrationsLast24h;
  long loginsLast24h;
  long failedLoginsLast24h;
  long activeSessions;
  long socialIdentities;
  long consentStatements;
  long grantedConsents;
  long withdrawnConsents;
  long pendingConsents; /// customers who still have to agree to a required statement
  long identityProviders;
  long activeIdentityProviders;
  long screenSets;
  long publishedScreenSets;
  long applications;
  long customerQuota; /// 0 = unlimited
  long identityProviderQuota;
  long applicationQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long warningsLast24h;
}

interface ICidStatisticsService {
  CidStatistics compute(TenantId t);
}
