/// Driven ports of the aggregates.
module uim.platform.customer_identity.ports.repositories.repositories;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

interface ICustomerRepository : ICidRepository!(Customer, CustomerId) {
  /// The customer with the e-mail address (lowercase), or Customer.init.
  Customer findByEmail(TenantId t, string email);
  /// Customers created at or after since (std time).
  size_t countSince(TenantId t, long since);
}

/// Sessions, identities, consent records and events reference their customer ("customerId").
interface ICustomerSessionRepository : ICidRepository!(CustomerSession, CustomerSessionId) {
  /// The session with the token hash, or CustomerSession.init.
  CustomerSession findByTokenHash(TenantId t, string tokenHash);
}

interface ISocialIdentityRepository : ICidRepository!(SocialIdentity, SocialIdentityId) {
}

interface IConsentStatementRepository : ICidRepository!(ConsentStatement, ConsentStatementId) {
}

/// Consent records also reference their statement ("statementId").
interface IConsentRecordRepository : ICidRepository!(ConsentRecord, ConsentRecordId) {
}

interface ICustomerEventRepository : ICidRepository!(CustomerEvent, CustomerEventId) {
  /// Events created at or after since, newest first.
  CustomerEvent[] findSince(TenantId t, long since);
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
}

interface IIdentityProviderRepository : ICidRepository!(IdentityProvider, IdentityProviderId) {
}

interface IScreenSetRepository : ICidRepository!(ScreenSet, ScreenSetId) {
}

interface ISitePolicyRepository : ICidRepository!(SitePolicy, SitePolicyId) {
}

interface IServiceAccountRepository : ICidRepository!(ServiceAccount, ServiceAccountId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : ICidRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : ICidRepository!(Role, RoleId) {
}

interface IUserAccountRepository : ICidRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : ICidRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct CidRepositories {
  ICustomerRepository customers;
  ICustomerSessionRepository sessions;
  ISocialIdentityRepository identities;
  IConsentStatementRepository statements;
  IConsentRecordRepository consents;
  ICustomerEventRepository events;
  IIdentityProviderRepository providers;
  IScreenSetRepository screenSets;
  ISitePolicyRepository policies;
  IServiceAccountRepository accounts;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
