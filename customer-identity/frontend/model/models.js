sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /**
   * The KPIs of the Statistics singleton on the overview: [kpi, icon, target]
   * (target: page[:tab] or page?filter=value, see Overview.onKpiPress).
   */
  var KPIS = [
    ["customers", "sap-icon://customer", "customers"],
    ["activeCustomers", "sap-icon://status-positive", "customers?cusStatus=active"],
    ["pendingCustomers", "sap-icon://pending", "customers?cusStatus=pending"],
    ["lockedCustomers", "sap-icon://locked", "customers?cusStatus=locked"],
    ["verifiedPercent", "sap-icon://email", "customers"],
    ["registrationsLast24h", "sap-icon://add-employee", "customers"],
    ["loginsLast24h", "sap-icon://visits", "activity:events"],
    ["failedLoginsLast24h", "sap-icon://alert", "activity:events?actAction=loginFailed"],
    ["activeSessions", "sap-icon://laptop", "activity:sessions"],
    ["socialIdentities", "sap-icon://chain-link", "configuration:providers"],
    ["grantedConsents", "sap-icon://accept", "consents:records"],
    ["pendingConsents", "sap-icon://request", "consents:records"],
    ["activeIdentityProviders", "sap-icon://shield", "configuration:providers"],
    ["publishedScreenSets", "sap-icon://screen-split-three", "configuration:screenSets"],
    ["applications", "sap-icon://key", "applications"],
    ["changesLast24h", "sap-icon://edit", "notifications"]
  ];

  /** KPIs only administrators see (the backend counts users, tenants and the audit log). */
  var ADMIN_KPIS = [
    ["users", "sap-icon://employee", "admin:users"],
    ["lockedUsers", "sap-icon://locked", "admin:users"],
    ["roles", "sap-icon://role", "admin:roles"],
    ["tenants", "sap-icon://building", "admin:tenants"],
    ["warningsLast24h", "sap-icon://message-warning", "admin:logs"]
  ];

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/identity.d). */
  var LISTS = {
    customerStates: ["pending", "active", "locked", "disabled"],
    registrationSources: ["site", "social", "federation", "admin", "import"],
    genders: ["unspecified", "female", "male", "diverse"],
    providerTypes: ["google", "facebook", "apple", "linkedin", "microsoft", "twitter", "saml", "oidc"],
    providerStates: ["active", "inactive"],
    sessionStates: ["active", "expired", "revoked"],
    loginMethods: ["password", "social", "federation"],
    consentTypes: ["termsOfService", "privacy", "marketing", "newsletter", "analytics", "thirdParty", "cookies"],
    legalBases: ["consent", "contract", "legalObligation", "vitalInterests", "publicTask", "legitimateInterests"],
    consentStates: ["granted", "outdated", "expired", "withdrawn"],
    consentSources: ["registration", "profile", "support", "import"],
    screenSetFlows: ["registration", "login", "profileUpdate", "passwordReset", "linkAccounts", "progressiveProfiling",
      "consent"],
    screenSetStates: ["draft", "published"],
    passwordStrengths: ["basic", "medium", "strong"],
    mfaMethods: ["none", "email", "sms", "totp"],
    customerActions: ["registered", "verified", "verificationSent", "loginSucceeded", "loginFailed", "locked", "unlocked",
      "logout", "sessionRevoked", "passwordChanged", "passwordResetRequested", "passwordReset", "profileUpdated",
      "statusChanged", "consentGranted", "consentWithdrawn", "identityLinked", "identityUnlinked", "dataExported"],
    accountStates: ["active", "revoked"],
    accountScopes: ["Read", "Authenticate", "Support", "Manage"],
    languages: ["en", "de"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). Segments,
     * scopes, locales and roles are edited as text "a, b"; attribute
     * mappings one "claim=attribute" per line; profile data as a JSON text.
     */
    emptyForms: function () {
      return {
        // customers (Manage) and customer care (Support)
        customer: { id: "", email: "", firstName: "", lastName: "", phone: "", locale: "en", country: "", birthDate: "",
          gender: "unspecified", segments: "", profileData: "", status: "active", emailVerified: false, password: "",
          edit: false },
        lock: { id: "", number: "", reason: "" },
        revoke: { id: "", number: "", reason: "" },
        consentDecision: { customerId: "", number: "", statementId: "", grant: true, note: "" },
        link: { customerId: "", number: "", providerId: "", externalId: "", email: "", displayName: "" },
        // configuration (Configure)
        statement: { id: "", name: "", description: "", consentType: "termsOfService", legalBasis: "consent",
          version: "1.0.0", documentUrl: "", text: "", required: false, active: true, validDays: "", edit: false },
        provider: { id: "", name: "", description: "", providerType: "google", clientId: "", clientSecret: "",
          issuerUrl: "", metadataUrl: "", redirectUri: "", scopes: "openid, email, profile", attributeMapping: "",
          status: "inactive", allowRegistration: true, linkByEmail: true, buttonText: "", edit: false },
        screenSet: { id: "", name: "", description: "", flow: "login", html: "", css: "", locales: "en, de",
          version: "1.0.0", edit: false },
        policy: { id: "", name: "", description: "", passwordMinLength: "10", passwordStrength: "medium",
          emailVerificationRequired: true, verificationHours: "72", mfaRequired: false, mfaMethod: "none",
          sessionMinutes: "1440", maxLoginAttempts: "5", lockoutMinutes: "15", captchaEnabled: false,
          socialLoginEnabled: true, registrationOpen: true, minimumAge: "16", pendingDays: "7",
          eventRetentionDays: "365", edit: false },
        // applications (Configure)
        account: { id: "", name: "", description: "", scopes: "Read, Authenticate", status: "active", expiresAt: "",
          edit: false },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxCustomers: "", maxIdentityProviders: "", maxApplications: "",
          edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, header (search, notifications), profile, settings. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        helpTopic: "start",
        tab: "",
        // filters
        cusStatus: "",
        cusSource: "",
        cusVerified: "",
        actAction: "",
        actSuccess: "",
        sesStatus: "",
        conState: "",
        conStatement: "",
        prvStatus: "",
        accStatus: "",
        logSeverity: "",
        logCategory: "",
        // the customer detail page
        customer: { id: "", consents: [] },
        // the secret of a new application (shown once)
        secret: { id: "", name: "", secret: "" },
        // header
        search: { term: "", hits: [], busy: false },
        notifications: { items: [], unread: 0, loaded: false, error: "" },
        version: "",
        // user menu
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        settings: {},
        lists: lists,
        form: this.emptyForms()
      });
    },

    /** "a, b; c" or lines → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** One value per line (values may contain commas: "message=a, b"). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** "key=value" lines → [{key, value}] (attribute mappings, profile data). */
    pairs: function (text) {
      return this.lines(text).map(function (line) {
        var i = line.indexOf("=");
        return i < 0 ? { key: line, value: "" } : { key: line.substring(0, i).trim(), value: line.substring(i + 1).trim() };
      });
    },

    /** A JSON text → value; fallback if empty or invalid. */
    parseJson: function (text, fallback) {
      if (text === undefined || text === null || text === "") {
        return fallback;
      }
      if (typeof text !== "string") {
        return text;
      }
      try {
        return JSON.parse(text);
      } catch (e) {
        return fallback;
      }
    },

    /** A number input: "" → undefined (left to the backend); "250" → 250; anything else → the text (rejected there). */
    number: function (text) {
      if (typeof text === "number") {
        return text;
      }
      var t = String(text === undefined || text === null ? "" : text).trim();
      if (!t) {
        return undefined;
      }
      var n = Number(t);
      return isNaN(n) ? t : n;
    },

    /** Path of an entity with a string key: "/Customers('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
