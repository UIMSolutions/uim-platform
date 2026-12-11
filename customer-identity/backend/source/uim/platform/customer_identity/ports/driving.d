/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.customer_identity.ports.driving;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct CidPorts {
  // customer identity
  ICustomerFlows flows;
  IManageCustomers customers;
  IManageSessions sessions;
  IManageIdentities identities;
  IManageConsents consents;
  ICustomerEvents events;
  // configuration
  IManageStatements statements;
  IManageProviders providers;
  IManageScreenSets screenSets;
  IManagePolicies policies;
  IManageAccounts accounts;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  ICidStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
