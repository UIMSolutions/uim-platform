sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/base/i18n/Localization"
], function (JSONModel, Localization) {
  "use strict";

  /**
   * Session of the built-in JWT login and the UI language.
   *   mode "jwt"    the backend requires a bearer token: login dialog, token in sessionStorage
   *   mode "xsuaa"  the approuter logs in and forwards its token (nothing to do here)
   *   mode "open"   no authentication (local development)
   * The token is kept per browser tab (sessionStorage) until it expires.
   * The language (en, de) is kept in localStorage and read by index.html
   * before UI5 starts; every backend request carries it as Accept-Language.
   */
  var KEY = "uim.alertnotification.session";
  var LANGUAGE_KEY = "uim.alertnotification.language";
  var LANGUAGES = ["en", "de"];
  var ALL_SCOPES = ["Read", "Operate", "Provision", "Configure", "Admin"];

  function readStored() {
    try {
      var s = JSON.parse(window.sessionStorage.getItem(KEY) || "null");
      return s && s.token && s.expiresAt > Date.now() / 1000 + 30 ? s : null;
    } catch (e) {
      return null;
    }
  }

  function store(value) {
    try {
      if (value) {
        window.sessionStorage.setItem(KEY, JSON.stringify(value));
      } else {
        window.sessionStorage.removeItem(KEY);
      }
    } catch (e) { /* private mode: keep the token in memory only */ }
  }

  /** "de-DE" → "de"; unsupported → "en" */
  function normalizeLanguage(tag) {
    var l = String(tag || "").toLowerCase().split(/[-_]/)[0];
    return LANGUAGES.indexOf(l) >= 0 ? l : "en";
  }

  function currentLanguage() {
    return normalizeLanguage(Localization.getLanguage());
  }

  function request(method, url, body, token) {
    var headers = { "Accept": "application/json", "Accept-Language": currentLanguage() };
    if (body) {
      headers["Content-Type"] = "application/json";
    }
    if (token) {
      headers.Authorization = "Bearer " + token;
    }
    return fetch(url, { method: method, headers: headers, body: body ? JSON.stringify(body) : undefined, credentials: "same-origin" })
      .then(function (response) {
        if (response.status === 204) {
          return {};
        }
        return response.json().catch(function () { return {}; }).then(function (json) {
          if (!response.ok) {
            var error = new Error((json.error && json.error.message) || response.statusText);
            error.status = response.status;
            throw error;
          }
          return json;
        });
      });
  }

  /** "Ada Lovelace" → "AL", "admin" → "AD" */
  function initials(name) {
    var parts = String(name || "").trim().split(/[\s._-]+/).filter(Boolean);
    if (parts.length === 0) {
      return "?";
    }
    if (parts.length === 1) {
      return parts[0].substring(0, 2).toUpperCase();
    }
    return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
  }

  return {
    /** Base path of the /auth endpoints (same origin as the OData service). */
    authRoot: "/auth",

    LANGUAGES: LANGUAGES,
    ALL_SCOPES: ALL_SCOPES,
    initials: initials,
    normalizeLanguage: normalizeLanguage,
    currentLanguage: currentLanguage,

    /**
     * Keep the language for the next start; if it differs from the running
     * UI language, reload in it and return true.
     */
    switchLanguage: function (language) {
      var l = normalizeLanguage(language);
      try {
        window.localStorage.setItem(LANGUAGE_KEY, l);
      } catch (e) { /* private mode: only this page */ }
      if (l !== currentLanguage()) {
        window.location.reload();
        return true;
      }
      return false;
    },

    createSessionModel: function () {
      return new JSONModel({
        mode: "open", loginRequired: false, authenticated: false, user: "", displayName: "", initials: "?", email: "",
        tenant: "", language: currentLanguage(), roles: [], scopes: ALL_SCOPES.slice(), isAdmin: true, canConfigure: true,
        canProvision: true, canOperate: true, token: "", expiresAt: 0
      });
    },

    /** Ask the backend which authentication applies (open if it cannot be reached, e.g. mock server). */
    loadConfig: function () {
      return request("GET", this.authRoot + "/config").catch(function () {
        return { mode: "open", loginRequired: false };
      });
    },

    /** The stored, still valid session or null. */
    stored: readStored,

    login: function (username, password, tenant) {
      var body = { username: username, password: password };
      if (tenant) {
        body.tenant = tenant;
      }
      return request("POST", this.authRoot + "/login", body).then(function (r) {
        var session = {
          token: r.access_token,
          expiresAt: Math.floor(Date.now() / 1000) + (r.expires_in || 3600),
          user: r.user
        };
        store(session);
        return session;
      });
    },

    changePassword: function (token, currentPassword, newPassword) {
      return request("POST", this.authRoot + "/password", { currentPassword: currentPassword, newPassword: newPassword }, token);
    },

    /** Change the own profile (display name, e-mail, language); updates the stored session. */
    updateProfile: function (token, profile) {
      return request("PATCH", this.authRoot + "/me", profile, token).then(function (user) {
        var s = readStored();
        if (s) {
          s.user = Object.assign({}, s.user, user);
          store(s);
        }
        return user;
      });
    },

    logout: function (token) {
      store(null);
      return request("POST", this.authRoot + "/logout", null, token).catch(function () { return {}; });
    },

    /** Call onExpired shortly before the token ends (never later than 24 days: setTimeout limit). */
    scheduleExpiry: function (session, onExpired) {
      var ms = Math.min((session.expiresAt - Date.now() / 1000 - 10) * 1000, 2000000000);
      if (ms > 0) {
        window.setTimeout(onExpired, ms);
      }
    },

    /** GET a REST resource of the service. */
    get: function (url, token) {
      return request("GET", url, null, token);
    },

    /**
     * Download a file of the service with the bearer token (an anchor with
     * the token cannot be used) and hand it to the browser as a download.
     */
    download: function (url, token, fileName) {
      var headers = { "Accept-Language": currentLanguage() };
      if (token) {
        headers.Authorization = "Bearer " + token;
      }
      return fetch(url, { headers: headers, credentials: "same-origin" }).then(function (response) {
        if (!response.ok) {
          return response.json().catch(function () { return {}; }).then(function (json) {
            var error = new Error((json.error && json.error.message) || response.statusText);
            error.status = response.status;
            throw error;
          });
        }
        return response.blob();
      }).then(function (blob) {
        var link = document.createElement("a");
        link.href = URL.createObjectURL(blob);
        link.download = fileName || "document";
        document.body.appendChild(link);
        link.click();
        window.setTimeout(function () {
          URL.revokeObjectURL(link.href);
          link.remove();
        }, 1000);
      });
    },

    /** Read a browser File as Base64 (without the "data:…;base64," prefix). */
    readBase64: function (file) {
      return new Promise(function (resolve, reject) {
        var reader = new FileReader();
        reader.onload = function () {
          var text = String(reader.result || "");
          resolve(text.substring(text.indexOf(",") + 1));
        };
        reader.onerror = function () { reject(reader.error); };
        reader.readAsDataURL(file);
      });
    },

    /**
     * PATCH an entity directly (the OData V4 model cannot set collection
     * valued properties). Fetches a CSRF token first (required behind the
     * approuter, harmless otherwise).
     */
    patch: function (serviceUrl, path, payload, token) {
      var headers = { "Accept": "application/json", "Content-Type": "application/json", "X-CSRF-Token": "Fetch",
        "Accept-Language": currentLanguage() };
      if (token) {
        headers.Authorization = "Bearer " + token;
      }
      return fetch(serviceUrl, { method: "HEAD", headers: headers, credentials: "same-origin" }).then(function (head) {
        headers["X-CSRF-Token"] = head.headers.get("X-CSRF-Token") || "unsafe";
        return fetch(serviceUrl.replace(/\/$/, "") + path, {
          method: "PATCH", headers: headers, body: JSON.stringify(payload), credentials: "same-origin"
        });
      }).then(function (response) {
        if (response.ok) {
          return response.status === 204 ? {} : response.json();
        }
        return response.json().catch(function () { return {}; }).then(function (json) {
          var error = new Error((json.error && json.error.message) || response.statusText);
          error.status = response.status;
          throw error;
        });
      });
    },

    /** Fill the session model from the auth config and a session (scopes drive what the UI offers). */
    apply: function (model, config, session) {
      var user = (session && session.user) || {};
      var scopes = user.scopes || (config.loginRequired ? [] : ALL_SCOPES.slice());
      var has = function (s) { return scopes.indexOf(s) >= 0; };
      var name = user.displayName || user.id || "";
      model.setData({
        mode: config.mode,
        loginRequired: !!config.loginRequired,
        authenticated: !!session,
        user: user.id || (config.loginRequired ? "" : "anonymous"), // open mode: the actor of the backend
        displayName: name,
        initials: name ? initials(name) : "", // no name: the avatar shows its person icon
        email: user.email || "",
        tenant: user.tenant || config.defaultTenant || "",
        language: currentLanguage(),
        roles: user.roles || [],
        scopes: scopes,
        isAdmin: has("Admin"),
        canConfigure: has("Configure"),
        canProvision: has("Provision") || has("Configure"), // Configure implies Provision
        canOperate: has("Operate") || has("Provision") || has("Configure"), // Provision implies Operate
        token: (session && session.token) || "",
        expiresAt: (session && session.expiresAt) || 0
      });
    }
  };
});
