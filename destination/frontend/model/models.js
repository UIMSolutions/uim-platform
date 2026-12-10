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
    ["destinations", "sap-icon://connected", "destinations"],
    ["activeDestinations", "sap-icon://status-positive", "destinations?dstStatus=active"],
    ["inactiveDestinations", "sap-icon://status-inactive", "destinations?dstStatus=inactive"],
    ["onPremiseDestinations", "sap-icon://factory", "destinations?dstProxy=OnPremise"],
    ["oauthDestinations", "sap-icon://key", "destinations"],
    ["instanceDestinations", "sap-icon://chain-link", "destinations?dstLevel=serviceInstance"],
    ["failedChecks", "sap-icon://error", "destinations?dstCheck=failed"],
    ["fragments", "sap-icon://puzzle", "fragments"],
    ["certificates", "sap-icon://locked", "certificates"],
    ["expiringCertificates", "sap-icon://fob-watch", "certificates?certStatus=expiring"],
    ["expiredCertificates", "sap-icon://past", "certificates?certStatus=expired"],
    ["lookups", "sap-icon://search", "destinations"],
    ["lookupsLast24h", "sap-icon://history", "destinations"],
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

  /** Value lists of the selects (the domain enumerations of the backend, domain/enumerations/destination.d). */
  var LISTS = {
    destinationTypes: ["HTTP", "RFC", "MAIL", "LDAP", "TCP"],
    proxyTypes: ["Internet", "OnPremise", "PrivateLink"],
    authentications: ["NoAuthentication", "BasicAuthentication", "OAuth2ClientCredentials", "OAuth2Password",
      "OAuth2JWTBearer", "OAuth2UserTokenExchange", "OAuth2SAMLBearerAssertion", "OAuth2TechnicalUserPropagation",
      "ClientCertificateAuthentication", "PrincipalPropagation", "SAMLAssertion"],
    levels: ["subaccount", "serviceInstance"],
    destinationStates: ["active", "inactive"],
    checkStates: ["unchecked", "ok", "warning", "failed"],
    certificateKinds: ["keystore", "truststore"],
    certificateFormats: ["pem", "der", "p12", "pfx", "jks"],
    certificateStates: ["valid", "expiring", "expired", "notYetValid", "unknown"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** Which credentials an authentication type needs (the fields of the destination and fragment dialogs). */
  var NEEDS = {
    user: ["BasicAuthentication", "OAuth2Password"],
    oauth: ["OAuth2ClientCredentials", "OAuth2Password", "OAuth2JWTBearer", "OAuth2UserTokenExchange",
      "OAuth2SAMLBearerAssertion", "OAuth2TechnicalUserPropagation"],
    keyStore: ["ClientCertificateAuthentication"]
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    ADMIN_KPIS: ADMIN_KPIS,
    LISTS: LISTS,
    NEEDS: NEEDS,

    /** Does an authentication type need user credentials ("user"), a client ("oauth") or a keystore ("keyStore")? */
    needs: function (what, authentication) {
      return (NEEDS[what] || []).indexOf(authentication) >= 0;
    },

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). Fragments and
     * roles are edited as text "a, b"; properties one "name=value" per line.
     * Secrets are write-only: empty keeps the stored value.
     */
    emptyForms: function () {
      return {
        // configuration (Manage)
        destination: { id: "", name: "", description: "", destinationType: "HTTP", url: "", proxyType: "Internet",
          locationId: "", authentication: "NoAuthentication", user: "", password: "", clientId: "", clientSecret: "",
          tokenServiceUrl: "", tokenServiceUser: "", tokenServicePassword: "", keyStoreId: "", trustStoreId: "",
          level: "subaccount", serviceInstance: "", fragments: "", properties: "", status: "active",
          hasPassword: false, hasClientSecret: false, hasTokenServicePassword: false, edit: false },
        fragment: { id: "", name: "", description: "", url: "", proxyType: "", locationId: "", authentication: "",
          user: "", password: "", clientId: "", clientSecret: "", tokenServiceUrl: "", tokenServiceUser: "",
          tokenServicePassword: "", keyStoreId: "", trustStoreId: "", properties: "", hasPassword: false,
          hasClientSecret: false, edit: false },
        certificate: { id: "", name: "", description: "", kind: "truststore", format: "pem", content: "", password: "",
          hasPassword: false, edit: false },
        "import": { content: "", overwrite: false },
        // lookup (Lookup): the find API of the destination service
        lookup: { name: "", serviceInstance: "", fragment: "", userToken: "" },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxDestinations: "", maxCertificates: "", maxFragments: "", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, header (search, notifications), profile, settings. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      lists.fragmentAuthentications = items([""].concat(LISTS.authentications)); // empty: the destination's
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        helpTopic: "start",
        tab: "",
        // filters
        dstType: "",
        dstProxy: "",
        dstAuth: "",
        dstLevel: "",
        dstStatus: "",
        dstCheck: "",
        certKind: "",
        certStatus: "",
        logSeverity: "",
        logCategory: "",
        // lookup result (destination page and lookup dialog)
        lookup: null,
        // export
        exportContent: "",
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

    /** One value per line (values may contain commas: "ldap.basedn=dc=example,dc=com"). */
    lines: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/\n/).map(function (s) { return s.trim(); }).filter(Boolean);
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

    /** Path of an entity with a string key: "/Destinations('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
