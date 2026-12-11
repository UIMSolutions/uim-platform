/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): customers and linked identities
/// Read / Manage; sessions, consents and the customer activity Read only
/// (actions change them: Support); consent statements, identity providers,
/// screen sets, site policies and applications Read / Configure; users,
/// roles, the audit log and the tenants Admin. The customer flows
/// (register, verify, login, social login, sessions, password reset and
/// change, own consents) need Authenticate; the customer care actions
/// (lock, unlock, verify, reset, revoke, consents on behalf) Support;
/// export Manage; publishing, activating, secrets, demo content and
/// housekeeping Configure. Times are Edm.DateTimeOffset; lists are string
/// collections. Passwords, password hashes, client secrets and session
/// tokens are never returned (a token only once, from the login).
module uim.platform.customer_identity.presentation.odata.model;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.customeridentity";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("tags" + "tagsText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

/// The client of a customer flow (sent by the site on behalf of the customer).
private ODataActionDef client(ODataActionDef a) {
  return a.parameter("ipAddress").parameter("userAgent").parameter("device");
}

ODataServiceModel customerIdentityModel() {
  auto m = new ODataServiceModel(odataNamespace, "CustomerIdentityService", "Customer Identity");

  // ── customers ───────────────────────────────────────────────────────────
  audited(listed(m.entitySet("Customers", "Customer")
      .property("id", Edm.string_, "Customer", false)
      .property("email", Edm.string_, "E-Mail", false)
      .property("firstName", Edm.string_, "First Name")
      .property("lastName", Edm.string_, "Last Name")
      .property("fullName", Edm.string_, "Name")
      .property("phone", Edm.string_, "Phone")
      .property("locale", Edm.string_, "Locale")
      .property("country", Edm.string_, "Country")
      .property("birthDate", Edm.string_, "Birth Date")
      .property("gender", Edm.string_, "Gender"), "segments", "Segments")
      .property("profileData", Edm.string_, "Profile Data")
      .property("status", Edm.string_, "Status")
      .property("source", Edm.string_, "Registered Via")
      .property("emailVerified", Edm.boolean, "E-Mail Verified")
      .property("emailVerifiedAt", Edm.dateTimeOffset, "Verified At")
      .property("password", Edm.string_, "Password")
      .property("hasPassword", Edm.boolean, "Has Password")
      .property("passwordChangedAt", Edm.dateTimeOffset, "Password Changed")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("lockedUntil", Edm.dateTimeOffset, "Locked Until")
      .property("lockReason", Edm.string_, "Lock Reason")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .property("lastLoginIp", Edm.string_, "Last Login IP")
      .property("loginCount", Edm.int32, "Logins")
      .property("identityCount", Edm.int32, "Linked Identities")
      .property("activeSessions", Edm.int32, "Active Sessions")
      .property("consentCount", Edm.int32, "Consents")
      .computed("fullName", "source", "emailVerifiedAt", "hasPassword", "passwordChangedAt", "failedLogins",
        "temporarilyLocked", "lockedUntil", "lockReason", "lastLoginAt", "lastLoginIp", "loginCount", "identityCount",
        "activeSessions", "consentCount"))
    .writable()
    .titled("Customer", "Customers", "fullName", "email")
    .columns("email", "fullName", "country", "status", "emailVerified", "source", "lastLoginAt")
    .filters("status", "source", "country", "emailVerified", "locale")
    .scopes(readScope, manageScope);

  audited(m.entitySet("Sessions", "Session")
      .property("id", Edm.string_, "Session", false)
      .property("customerId", Edm.string_, "Customer")
      .property("customerEmail", Edm.string_, "Customer E-Mail")
      .property("method", Edm.string_, "Login Method")
      .property("providerId", Edm.string_, "Identity Provider")
      .property("ipAddress", Edm.string_, "IP Address")
      .property("userAgent", Edm.string_, "User Agent")
      .property("device", Edm.string_, "Device")
      .property("startedAt", Edm.dateTimeOffset, "Started")
      .property("expiresAt", Edm.dateTimeOffset, "Expires")
      .property("lastSeenAt", Edm.dateTimeOffset, "Last Seen")
      .property("endedAt", Edm.dateTimeOffset, "Ended")
      .property("status", Edm.string_, "Status")
      .property("endReason", Edm.string_, "End Reason")
      .property("active", Edm.boolean, "Active")
      .computed("customerEmail", "active"))
    .writable(false, false, false)
    .titled("Session", "Sessions", "customerEmail", "device")
    .columns("startedAt", "customerEmail", "method", "device", "ipAddress", "status", "lastSeenAt")
    .filters("customerId", "status", "method", "providerId")
    .scopes(readScope, supportScope);

  audited(m.entitySet("Identities", "Identity")
      .property("id", Edm.string_, "Identity", false)
      .property("customerId", Edm.string_, "Customer", false)
      .property("customerEmail", Edm.string_, "Customer E-Mail")
      .property("providerId", Edm.string_, "Identity Provider", false)
      .property("providerName", Edm.string_, "Provider Name")
      .property("providerType", Edm.string_, "Provider Type")
      .property("externalId", Edm.string_, "External ID", false)
      .property("email", Edm.string_, "E-Mail at Provider")
      .property("displayName", Edm.string_, "Display Name")
      .property("linkedAt", Edm.dateTimeOffset, "Linked")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .property("logins", Edm.int32, "Logins")
      .computed("customerEmail", "providerName", "providerType", "linkedAt", "lastLoginAt", "logins"))
    .writable(true, false, true)
    .titled("Linked Identity", "Linked Identities", "providerName", "externalId")
    .columns("customerEmail", "providerName", "providerType", "externalId", "email", "lastLoginAt")
    .filters("customerId", "providerId", "providerType")
    .scopes(readScope, manageScope);

  audited(m.entitySet("Consents", "Consent")
      .property("id", Edm.string_, "Consent", false)
      .property("customerId", Edm.string_, "Customer")
      .property("customerEmail", Edm.string_, "Customer E-Mail")
      .property("statementId", Edm.string_, "Statement")
      .property("statementName", Edm.string_, "Statement Name")
      .property("consentType", Edm.string_, "Consent Type")
      .property("statementVersion", Edm.string_, "Version")
      .property("currentVersion", Edm.string_, "Current Version")
      .property("status", Edm.string_, "Status")
      .property("state", Edm.string_, "State")
      .property("source", Edm.string_, "Source")
      .property("grantedAt", Edm.dateTimeOffset, "Granted")
      .property("withdrawnAt", Edm.dateTimeOffset, "Withdrawn")
      .property("expiresAt", Edm.dateTimeOffset, "Expires")
      .property("ipAddress", Edm.string_, "IP Address")
      .property("locale", Edm.string_, "Locale")
      .property("note", Edm.string_, "Note")
      .computed("customerEmail", "statementName", "consentType", "currentVersion", "state"))
    .writable(false, false, false)
    .titled("Consent", "Consents", "statementName", "customerEmail")
    .columns("customerEmail", "statementName", "statementVersion", "state", "source", "grantedAt", "withdrawnAt")
    .filters("customerId", "statementId", "status", "state", "source")
    .scopes(readScope, supportScope);

  audited(m.entitySet("CustomerEvents", "CustomerEvent")
      .property("id", Edm.string_, "Event", false)
      .property("customerId", Edm.string_, "Customer")
      .property("customerEmail", Edm.string_, "Customer E-Mail")
      .property("action", Edm.string_, "Action")
      .property("success", Edm.boolean, "Success")
      .property("ipAddress", Edm.string_, "IP Address")
      .property("userAgent", Edm.string_, "User Agent")
      .property("details", Edm.string_, "Details")
      .computed("customerEmail"))
    .writable(false, false, false)
    .titled("Customer Event", "Customer Activity", "action", "customerEmail")
    .columns("createdAt", "customerEmail", "action", "success", "ipAddress", "details")
    .filters("customerId", "action", "success")
    .scopes(readScope, readScope);

  // ── configuration ───────────────────────────────────────────────────────
  audited(m.entitySet("ConsentStatements", "ConsentStatement")
      .property("id", Edm.string_, "Statement", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("consentType", Edm.string_, "Consent Type")
      .property("legalBasis", Edm.string_, "Legal Basis")
      .property("version", Edm.string_, "Version")
      .property("documentUrl", Edm.string_, "Document")
      .property("text", Edm.string_, "Text")
      .property("required", Edm.boolean, "Required")
      .property("active", Edm.boolean, "Active")
      .property("validDays", Edm.int32, "Validity (Days)")
      .property("granted", Edm.int32, "Granted")
      .property("outdated", Edm.int32, "Outdated")
      .property("withdrawn", Edm.int32, "Withdrawn")
      .computed("granted", "outdated", "withdrawn"))
    .writable()
    .titled("Consent Statement", "Consent Statements", "name", "version")
    .columns("name", "consentType", "version", "required", "active", "granted", "outdated")
    .filters("consentType", "legalBasis", "required", "active")
    .scopes(readScope, configureScope);

  audited(listed(listed(m.entitySet("IdentityProviders", "IdentityProvider")
      .property("id", Edm.string_, "Provider", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("providerType", Edm.string_, "Type")
      .property("clientId", Edm.string_, "Client ID")
      .property("clientSecret", Edm.string_, "Client Secret")
      .property("secretHint", Edm.string_, "Secret")
      .property("issuerUrl", Edm.string_, "Issuer URL")
      .property("metadataUrl", Edm.string_, "Metadata URL")
      .property("redirectUri", Edm.string_, "Redirect URI"), "scopes", "Scopes"), "attributeMapping",
      "Attribute Mapping")
      .property("status", Edm.string_, "Status")
      .property("allowRegistration", Edm.boolean, "Registers Customers")
      .property("linkByEmail", Edm.boolean, "Links by E-Mail")
      .property("buttonText", Edm.string_, "Button Text")
      .property("logins", Edm.int32, "Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .property("linkedIdentities", Edm.int32, "Linked Identities")
      .computed("secretHint", "logins", "lastLoginAt", "linkedIdentities"))
    .writable()
    .titled("Identity Provider", "Identity Providers", "name", "providerType")
    .columns("name", "providerType", "status", "allowRegistration", "linkedIdentities", "lastLoginAt")
    .filters("providerType", "status")
    .scopes(readScope, configureScope);

  audited(listed(m.entitySet("ScreenSets", "ScreenSet")
      .property("id", Edm.string_, "Screen Set", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("flow", Edm.string_, "Flow")
      .property("html", Edm.string_, "HTML")
      .property("css", Edm.string_, "CSS"), "locales", "Locales")
      .property("version", Edm.string_, "Version")
      .property("status", Edm.string_, "Status")
      .property("publishedAt", Edm.dateTimeOffset, "Published")
      .property("publishedBy", Edm.string_, "Published By")
      .property("revision", Edm.int32, "Revision")
      .computed("status", "publishedAt", "publishedBy", "revision"))
    .writable()
    .titled("Screen Set", "Screen Sets", "name", "flow")
    .columns("name", "flow", "version", "localesText", "status", "publishedAt")
    .filters("flow", "status")
    .scopes(readScope, configureScope);

  audited(m.entitySet("SitePolicies", "SitePolicy")
      .property("id", Edm.string_, "Policy", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("active", Edm.boolean, "Active")
      .property("passwordMinLength", Edm.int32, "Min. Password Length")
      .property("passwordStrength", Edm.string_, "Password Strength")
      .property("emailVerificationRequired", Edm.boolean, "E-Mail Verification")
      .property("verificationHours", Edm.int32, "Code Validity (h)")
      .property("mfaRequired", Edm.boolean, "MFA Required")
      .property("mfaMethod", Edm.string_, "MFA Method")
      .property("sessionMinutes", Edm.int32, "Session (min)")
      .property("maxLoginAttempts", Edm.int32, "Max. Login Attempts")
      .property("lockoutMinutes", Edm.int32, "Lockout (min)")
      .property("captchaEnabled", Edm.boolean, "CAPTCHA")
      .property("socialLoginEnabled", Edm.boolean, "Social Login")
      .property("registrationOpen", Edm.boolean, "Registration Open")
      .property("minimumAge", Edm.int32, "Minimum Age")
      .property("pendingDays", Edm.int32, "Pending Days")
      .property("eventRetentionDays", Edm.int32, "Activity Retention (Days)")
      .computed("active"))
    .writable()
    .titled("Site Policy", "Site Policies", "name", "description")
    .columns("name", "active", "passwordMinLength", "passwordStrength", "mfaRequired", "sessionMinutes",
      "maxLoginAttempts")
    .filters("active", "mfaRequired")
    .scopes(readScope, configureScope);

  audited(listed(m.entitySet("ServiceAccounts", "ServiceAccount")
      .property("id", Edm.string_, "Client ID", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("status", Edm.string_, "Status")
      .property("expiresAt", Edm.string_, "Expires")
      .property("secretHint", Edm.string_, "Secret")
      .property("secretCreatedAt", Edm.dateTimeOffset, "Secret Created")
      .property("lastUsedAt", Edm.dateTimeOffset, "Last Used")
      .property("usable", Edm.boolean, "Usable")
      .property("secret", Edm.string_, "New Secret")
      .computed("secretHint", "secretCreatedAt", "lastUsedAt", "usable", "secret"))
    .writable()
    .titled("Application", "Applications", "name", "id")
    .columns("id", "name", "scopesText", "status", "expiresAt", "lastUsedAt")
    .filters("status")
    .scopes(readScope, configureScope);

  // ── multi tenancy ───────────────────────────────────────────────────────
  audited(m.entitySet("Tenants", "Tenant")
      .property("id", Edm.string_, "Tenant", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("plan", Edm.string_, "Plan")
      .property("status", Edm.string_, "Status")
      .property("adminUser", Edm.string_, "Administrator")
      .property("adminPassword", Edm.string_, "Administrator Password")
      .property("contactEmail", Edm.string_, "Contact E-Mail")
      .property("maxCustomers", Edm.int32, "Max. Customers")
      .property("maxIdentityProviders", Edm.int32, "Max. Identity Providers")
      .property("maxApplications", Edm.int32, "Max. Applications")
      .property("customerQuota", Edm.int32, "Customer Quota")
      .property("providerQuota", Edm.int32, "Provider Quota")
      .property("applicationQuota", Edm.int32, "Application Quota")
      .property("customers", Edm.int32, "Customers")
      .property("providers", Edm.int32, "Identity Providers")
      .property("users", Edm.int32, "Users")
      .computed("customerQuota", "providerQuota", "applicationQuota", "customers", "providers", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "customers", "providers", "users", "adminUser")
    .filters("plan", "status")
    .scopes(adminScope, adminScope);
  // ── identity and access management ──────────────────────────────────────
  audited(listed(listed(m.entitySet("Users", "User")
      .property("id", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("language", Edm.string_, "Language")
      .property("password", Edm.string_, "Password"), "roles", "Roles"), "scopes", "Scopes")
      .property("locked", Edm.boolean, "Locked")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .computed("scopes", "temporarilyLocked", "failedLogins", "lastLoginAt"))
    .writable()
    .titled("User", "Users", "id", "displayName")
    .columns("id", "displayName", "email", "rolesText", "language", "locked", "lastLoginAt")
    .filters("locked", "language")
    .scopes(adminScope, adminScope);
  audited(listed(m.entitySet("Roles", "Role")
      .property("id", Edm.string_, "Role", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("userCount", Edm.int32, "Users")
      .computed("builtIn", "userCount"))
    .writable()
    .titled("Role", "Roles", "name", "description")
    .columns("id", "name", "scopesText", "builtIn", "userCount")
    .filters("builtIn")
    .scopes(adminScope, adminScope);
  audited(m.entitySet("LogEntries", "LogEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("eventType", Edm.string_, "Event")
      .property("subject", Edm.string_, "Subject")
      .property("actor", Edm.string_, "User")
      .property("message", Edm.string_, "Message")
      .property("details", Edm.string_, "Details"))
    .writable(false, false, false)
    .titled("Log Entry", "Audit Log", "message", "eventType")
    .columns("createdAt", "severity", "category", "eventType", "actor", "message")
    .filters("category", "severity", "eventType", "actor", "subject")
    .scopes(adminScope, adminScope);

  // ── statistics ──────────────────────────────────────────────────────────
  auto stats = m.singletonSet("Statistics", "Statistic").keyed("tenantId")
    .property("tenantId", Edm.string_, "Tenant", false);
  foreach (name; statisticNames)
    stats.property(name, Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, configureScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  m.complexType("CountResult").property("count", Edm.int32, "Count");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  m.complexType("ContentResult").property("content", Edm.string_, "Content");
  m.complexType("CodeResult").property("customerId", Edm.string_, "Customer").property("sent", Edm.boolean, "Sent")
    .property("code", Edm.string_, "Code").property("expiresAt", Edm.dateTimeOffset, "Expires");
  m.complexType("FlowResult")
    .property("customerId", Edm.string_, "Customer")
    .property("email", Edm.string_, "E-Mail")
    .property("status", Edm.string_, "Status")
    .property("sessionId", Edm.string_, "Session")
    .property("token", Edm.string_, "Token")
    .property("expiresAt", Edm.dateTimeOffset, "Expires")
    .property("pendingConsents", Edm.string_, "Pending Consents")
    .property("registered", Edm.boolean, "Registered")
    .property("linked", Edm.boolean, "Linked")
    .property("verificationRequired", Edm.boolean, "Verification Required")
    .property("code", Edm.string_, "Code");

  // ── customer flows (Authenticate) ───────────────────────────────────────
  client(m.action("RegisterCustomer", "FlowResult").parameter("email", Edm.string_, false)
      .parameter("password", Edm.string_, false).parameter("firstName").parameter("lastName").parameter("phone")
      .parameter("locale").parameter("country").parameter("birthDate").parameter("profileData").parameter("consents"))
    .labelled("Register").requires(authenticateScope);
  client(m.action("VerifyEmail", "Customer").parameter("email", Edm.string_, false)
      .parameter("code", Edm.string_, false)).labelled("Verify E-Mail").requires(authenticateScope);
  m.action("SendVerification", "CodeResult").parameter("email", Edm.string_, false)
    .labelled("Send Verification").requires(authenticateScope);
  client(m.action("LoginCustomer", "FlowResult").parameter("email", Edm.string_, false)
      .parameter("password", Edm.string_, false)).labelled("Login").requires(authenticateScope);
  client(m.action("SocialLogin", "FlowResult").parameter("providerId", Edm.string_, false)
      .parameter("externalId", Edm.string_, false).parameter("claims")).labelled("Social Login")
    .requires(authenticateScope);
  m.action("ValidateSession", "FlowResult").parameter("token", Edm.string_, false).labelled("Validate Session")
    .requires(authenticateScope);
  client(m.action("LogoutCustomer", "CountResult").parameter("token", Edm.string_, false)).labelled("Logout")
    .requires(authenticateScope);
  m.action("RequestPasswordReset", "CodeResult").parameter("email", Edm.string_, false)
    .labelled("Request Password Reset").requires(authenticateScope);
  client(m.action("CompletePasswordReset", "Customer").parameter("email", Edm.string_, false)
      .parameter("code", Edm.string_, false).parameter("newPassword", Edm.string_, false))
    .labelled("Reset Password").requires(authenticateScope);
  client(m.action("ChangeCustomerPassword", "Customer").parameter("token", Edm.string_, false)
      .parameter("currentPassword", Edm.string_, false).parameter("newPassword", Edm.string_, false))
    .labelled("Change Password").requires(authenticateScope);
  client(m.action("DecideOwnConsent", "Consent").parameter("token", Edm.string_, false)
      .parameter("statementId", Edm.string_, false).parameter("grant", Edm.boolean, false))
    .labelled("Grant / Withdraw Consent").requires(authenticateScope);

  // ── customer care (Support) and data protection (Manage) ────────────────
  m.action("LockCustomer", "Customer").parameter("id", Edm.string_, false).parameter("reason")
    .labelled("Lock").requires(supportScope);
  m.action("UnlockCustomer", "Customer").parameter("id", Edm.string_, false).labelled("Unlock")
    .requires(supportScope);
  m.action("VerifyCustomer", "Customer").parameter("id", Edm.string_, false).labelled("Confirm E-Mail")
    .requires(supportScope);
  m.action("SendPasswordReset", "CodeResult").parameter("id", Edm.string_, false).labelled("Send Password Reset")
    .requires(supportScope);
  m.action("RevokeCustomerSessions", "CountResult").parameter("id", Edm.string_, false).parameter("reason")
    .labelled("End All Sessions").requires(supportScope);
  m.action("RevokeSession", "Session").parameter("id", Edm.string_, false).parameter("reason")
    .labelled("End Session").requires(supportScope);
  m.action("GrantConsent", "Consent").parameter("customerId", Edm.string_, false)
    .parameter("statementId", Edm.string_, false).parameter("note").labelled("Grant Consent").requires(supportScope);
  m.action("WithdrawConsent", "Consent").parameter("customerId", Edm.string_, false)
    .parameter("statementId", Edm.string_, false).parameter("note").labelled("Withdraw Consent")
    .requires(supportScope);
  m.action("ExportCustomer", "ContentResult").parameter("id", Edm.string_, false).labelled("Export Data")
    .requires(manageScope);

  // ── configuration and administration ────────────────────────────────────
  m.action("PublishScreenSet", "ScreenSet").parameter("id", Edm.string_, false).labelled("Publish")
    .requires(configureScope);
  m.action("ActivatePolicy", "SitePolicy").parameter("id", Edm.string_, false).labelled("Activate")
    .requires(configureScope);
  m.action("RotateSecret", "ServiceAccount").parameter("id", Edm.string_, false).labelled("New Secret")
    .requires(configureScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["statements", "providers", "screenSets", "customers", "identities", "consents",
    "sessions", "applications"];
enum string[] housekeepingResultNames = ["expiredSessions", "purgedSessions", "removedPendingCustomers",
    "customerEvents", "logEntries"];
/// "runningJobs" → "Running Jobs", "logEntriesLast24h" → "Log Entries (24 h)",
/// "ratePercent" → "Rate (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Kb": " (KB)", "Mb": " (MB)", "Ms": " (ms)", "Percent": " (%)"])
    if (name.endsWith(unit)) {
      name = name[0 .. $ - unit.length];
      suffix = text;
    }
  string label;
  foreach (i, dchar c; name) {
    if (i == 0)
      label ~= toUpper(c);
    else {
      if (isUpper(c))
        label ~= ' ';
      label ~= c;
    }
  }
  return label ~ suffix;
}

///
unittest {
  import std.traits : FieldNameTuple;

  auto m = customerIdentityModel();
  m.validate();
  assert(m.has("Customers") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Customers").propertyOf("segmentsText").computed && !m.find("Customers").propertyOf("segments").computed);
  assert(m.find("ServiceAccounts").propertyOf("secret").computed && !m.find("IdentityProviders").propertyOf("clientSecret").computed);
  assert(m.findAction("LoginCustomer").returnEdmType == "uim.customeridentity.FlowResult");
  assert(statisticLabel("loginsLast24h") == "Logins (24 h)" && statisticLabel("verifiedPercent") == "Verified (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
