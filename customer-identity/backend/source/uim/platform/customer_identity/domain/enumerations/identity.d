/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive,
/// so "PASSWORD_RESET", "password-reset" and "passwordReset" name the same value).
module uim.platform.customer_identity.domain.enumerations.identity;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// Lifecycle of a customer account:
///   pending   registered, e-mail not verified yet (when the policy requires it)
///   active    can log in
///   locked    locked by customer care (failed logins lock only temporarily)
///   disabled  deactivated (no login, kept for its data)
enum CustomerStatus : string {
  pending = "pending",
  active = "active",
  locked = "locked",
  disabled = "disabled"
}

/// How a customer account came into being.
enum RegistrationSource : string {
  site = "site", /// self registration with e-mail and password
  social = "social", /// first login with a social network
  federation = "federation", /// first login with a SAML or OIDC identity provider
  admin = "admin", /// created by customer care
  import_ = "import" /// imported
}

enum Gender : string {
  unspecified = "unspecified",
  female = "female",
  male = "male",
  diverse = "diverse"
}

/// Kind of an identity provider: social networks or enterprise federation.
enum IdentityProviderType : string {
  google = "google",
  facebook = "facebook",
  apple = "apple",
  linkedin = "linkedin",
  microsoft = "microsoft",
  twitter = "twitter",
  saml = "saml",
  oidc = "oidc"
}

/// Only active providers accept logins.
enum ProviderStatus : string {
  active = "active",
  inactive = "inactive"
}

/// active → expired (after its lifetime) | revoked (logout, customer care, lock)
enum SessionStatus : string {
  active = "active",
  expired = "expired",
  revoked = "revoked"
}

/// How a session was opened.
enum LoginMethod : string {
  password = "password",
  social = "social",
  federation = "federation"
}

/// What a consent statement is about.
enum ConsentType : string {
  termsOfService = "termsOfService",
  privacy = "privacy",
  marketing = "marketing",
  newsletter = "newsletter",
  analytics = "analytics",
  thirdParty = "thirdParty",
  cookies = "cookies"
}

/// GDPR Art. 6 (1) legal basis of a processing.
enum LegalBasis : string {
  consent = "consent",
  contract = "contract",
  legalObligation = "legalObligation",
  vitalInterests = "vitalInterests",
  publicTask = "publicTask",
  legitimateInterests = "legitimateInterests"
}

enum ConsentStatus : string {
  granted = "granted",
  withdrawn = "withdrawn"
}

/// Where a consent decision was recorded.
enum ConsentSource : string {
  registration = "registration",
  profile = "profile", /// the customer on a site or in an app
  support = "support", /// customer care on behalf of the customer
  import_ = "import"
}

/// State of a customer's consent to a statement (computed).
enum ConsentState : string {
  granted = "granted",
  outdated = "outdated", /// granted for an older version of the statement
  expired = "expired", /// granted, but older than the statement's validity
  withdrawn = "withdrawn",
  missing = "missing"
}

/// The flow of a screen set (the hosted UI of a site).
enum ScreenSetFlow : string {
  registration = "registration",
  login = "login",
  profileUpdate = "profileUpdate",
  passwordReset = "passwordReset",
  linkAccounts = "linkAccounts",
  progressiveProfiling = "progressiveProfiling",
  consent = "consent"
}

/// draft → published (one per flow) → archived
enum ScreenSetStatus : string {
  draft = "draft",
  published = "published",
  archived = "archived"
}

/// Password rules of a site policy:
///   basic   the minimum length
///   medium  plus letters and digits
///   strong  plus upper and lower case letters, digits and a special character
enum PasswordStrength : string {
  basic = "basic",
  medium = "medium",
  strong = "strong"
}

/// Second factor of the logins (recorded; the codes are sent by the site).
enum MfaMethod : string {
  none = "none",
  email = "email",
  sms = "sms",
  totp = "totp"
}

/// The activity of a customer (customer events).
enum CustomerAction : string {
  registered = "registered",
  verified = "verified",
  verificationSent = "verificationSent",
  loginSucceeded = "loginSucceeded",
  loginFailed = "loginFailed",
  locked = "locked",
  unlocked = "unlocked",
  logout = "logout",
  sessionRevoked = "sessionRevoked",
  passwordChanged = "passwordChanged",
  passwordResetRequested = "passwordResetRequested",
  passwordReset = "passwordReset",
  profileUpdated = "profileUpdated",
  statusChanged = "statusChanged",
  consentGranted = "consentGranted",
  consentWithdrawn = "consentWithdrawn",
  identityLinked = "identityLinked",
  identityUnlinked = "identityUnlinked",
  dataExported = "dataExported"
}

enum AccountStatus : string {
  active = "active",
  revoked = "revoked"
}

/// Subscription plan of a tenant (default quotas).
enum TenantPlan : string {
  free = "free",
  standard = "standard",
  enterprise = "enterprise"
}

/// A suspended tenant cannot log in or call the service.
enum TenantStatus : string {
  active = "active",
  suspended = "suspended"
}

/// How a tenant was registered: by an administrator of the provider, or by
/// a SaaS subscription (SAP BTP saas-registry) — then without a local
/// administrator (the users come from XSUAA).
enum TenantOrigin : string {
  manual = "manual",
  subscription = "subscription"
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// logins of users and customers, passwords, tokens, application secrets
  administration = "administration", /// users, roles, tenants, log purge
  configuration = "configuration", /// providers, screen sets, policies, consent statements, applications
  operation = "operation", /// customers, consents, sessions, identities, exports
  system = "system" /// start, demo content, housekeeping
}

/// Customer actions that are failures (warnings in the activity).
bool isFailure(CustomerAction a) pure {
  return a == CustomerAction.loginFailed || a == CustomerAction.locked;
}

///
unittest {
  assert(isFailure(CustomerAction.loginFailed) && !isFailure(CustomerAction.loginSucceeded));
  assert(cast(string) RegistrationSource.import_ == "import" && cast(string) ConsentSource.import_ == "import");
}
