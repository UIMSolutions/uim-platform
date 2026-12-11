/// Driving ports of the customer identity: the customer flows of sites and
/// apps, customers, sessions, linked identities, consents, the customer
/// activity, the configuration (identity providers, screen sets, site
/// policies, consent statements), applications, the tenant registry and
/// the housekeeping.
module uim.platform.customer_identity.ports.usecases.identity;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// The customer flows (Authenticate; resending codes also Support). Every
/// flow records the customer's activity.
interface ICustomerFlows {
  /// Self registration with e-mail and password and the consents given
  /// (required statements must be among them). Pending until the e-mail
  /// is verified, when the policy requires it.
  RegistrationResult register(RegistrationRequest r);
  /// Confirm the e-mail address with the code sent at registration.
  Customer verifyEmail(TenantId t, string email, string code, const Caller caller, ClientInfo client);
  /// Send a new verification code to a pending customer.
  CodeResult sendVerification(TenantId t, string email, const Caller caller);
  /// Login with e-mail and password: a new session (the token is returned once).
  SessionResult login(CustomerLoginRequest r);
  /// Login with a social or federated identity: the linked customer, a
  /// customer with the same e-mail (linkByEmail) or a new one (allowRegistration).
  SessionResult socialLogin(SocialLoginRequest r);
  /// The customer of an active session (refreshes its last use).
  SessionResult validateSession(TenantId t, string token, const Caller caller);
  /// End the session of the token.
  void logout(TenantId t, string token, const Caller caller, ClientInfo client);
  /// Send a password reset code (no error for unknown addresses).
  CodeResult requestPasswordReset(TenantId t, string email, const Caller caller);
  /// Set a new password with the reset code; ends all sessions.
  Customer completePasswordReset(TenantId t, string email, string code, string newPassword, const Caller caller,
    ClientInfo client);
  /// Change the password of the session's customer (the current one must be given).
  Customer changePassword(TenantId t, string token, string currentPassword, string newPassword, const Caller caller,
    ClientInfo client);
  /// Grant or withdraw a consent as the session's customer.
  ConsentRecord decideConsent(TenantId t, string token, string statementId, bool grant, const Caller caller,
    ClientInfo client);
}

/// Customers (read: Read; write and erase: Manage; care actions: Support).
/// Deleting a customer erases the account with its sessions, identities,
/// consents and activity (right to erasure).
interface IManageCustomers : IManageResource!(Customer, CustomerId, CustomerInput) {
  /// Lock (status locked) and end the sessions.
  Customer lock(TenantId t, CustomerId id, string reason, const Caller caller);
  /// Unlock a locked or temporarily locked customer.
  Customer unlock(TenantId t, CustomerId id, const Caller caller);
  /// Confirm the e-mail address on behalf of the customer.
  Customer markVerified(TenantId t, CustomerId id, const Caller caller);
  /// Send a password reset code to the customer.
  CodeResult sendPasswordReset(TenantId t, CustomerId id, const Caller caller);
  /// End every active session of the customer; returns the count.
  size_t revokeSessions(TenantId t, CustomerId id, string reason, const Caller caller);
  /// All data of the customer (right of access / data portability; Manage).
  Json exportData(TenantId t, CustomerId id, const Caller caller);
}

/// Sessions (read: Read; revoke: Support).
interface IManageSessions {
  CustomerSession get(TenantId t, CustomerSessionId id, const Caller caller);
  CustomerSession[] list(TenantId t, const Caller caller);
  CustomerSession revoke(TenantId t, CustomerSessionId id, string reason, const Caller caller);
}

/// Linked identities (read: Read; link and unlink: Manage).
interface IManageIdentities : IManageResource!(SocialIdentity, SocialIdentityId, IdentityLinkInput) {
}

/// Consent records (read: Read; grant and withdraw on behalf of a customer: Support).
interface IManageConsents {
  ConsentRecord get(TenantId t, ConsentRecordId id, const Caller caller);
  ConsentRecord[] list(TenantId t, const Caller caller);
  /// Grant (the current version of the statement) or withdraw.
  ConsentRecord decide(ConsentDecision d);
  /// The state of every active statement for the customer.
  ConsentOverview[] overview(TenantId t, CustomerId id, const Caller caller);
}

/// The customer activity (Read).
interface ICustomerEvents {
  CustomerEvent get(TenantId t, CustomerEventId id, const Caller caller);
  CustomerEvent[] list(TenantId t, const Caller caller);
}

/// Consent statements (Configure). Statements with records cannot be deleted.
interface IManageStatements : IManageResource!(ConsentStatement, ConsentStatementId, ConsentStatementInput) {
}

/// Identity providers (Configure). The client secret is write-only; a
/// provider with linked identities cannot be deleted.
interface IManageProviders : IManageResource!(IdentityProvider, IdentityProviderId, IdentityProviderInput) {
}

/// Screen sets (Configure); one published per flow.
interface IManageScreenSets : IManageResource!(ScreenSet, ScreenSetId, ScreenSetInput) {
  /// Publish (the published screen set of the same flow is archived).
  ScreenSet publish(TenantId t, ScreenSetId id, const Caller caller);
}

/// Site policies (Configure); exactly one is active.
interface IManagePolicies : IManageResource!(SitePolicy, SitePolicyId, SitePolicyInput) {
  /// Make the policy the active one.
  SitePolicy activate(TenantId t, SitePolicyId id, const Caller caller);
  /// The active policy (the built-in default if the tenant has none).
  SitePolicy activePolicy(TenantId t);
  /// Create the default policy if the tenant has none; returns true if created.
  bool ensureDefault(TenantId t);
}

/// Applications (service accounts; Configure). The secret is returned once
/// by rotateSecret (also right after the creation).
interface IManageAccounts : IManageResource!(ServiceAccount, ServiceAccountId, AccountInput) {
  /// A new secret (the old one stops working); returns the plain secret.
  string rotateSecret(TenantId t, ServiceAccountId id, const Caller caller);
  /// Check client credentials and issue a token (throws unauthorized).
  IssuedToken authenticate(TenantId t, string clientId, string clientSecret);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, default policy, its
/// administrator); deleting one offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// Expire sessions, purge ended sessions, remove unverified customers
  /// beyond the policy's pendingDays, purge customer activity and audit
  /// log entries beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
