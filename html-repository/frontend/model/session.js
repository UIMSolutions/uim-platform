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
  var KEY = "uim.htmlrepository.session";
  var LANGUAGE_KEY = "uim.htmlrepository.language";
  var LANGUAGES = ["en", "de"];
  var ALL_SCOPES = ["Read", "Deploy", "Manage", "Admin"];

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
        tenant: "", language: currentLanguage(), roles: [], scopes: ALL_SCOPES.slice(), isAdmin: true, isProvider: true, canManage: true,
        canDeploy: true, token: "", expiresAt: 0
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

    /** POST to a REST endpoint of the service. */
    post: function (url, body, token) {
      return request("POST", url, body, token);
    },

    /**
     * PATCH an entity directly (the OData V4 model cannot set collection
     * valued properties). Fetches a CSRF token first (required behind the
     * approuter, harmless otherwise).
     */
    patch: function (serviceUrl, path, payload, token) {
      return this.modify("PATCH", serviceUrl, path, payload, token);
    },

    /** DELETE an entity directly (rows shown from the view model, without an OData context). */
    remove: function (serviceUrl, path, token) {
      return this.modify("DELETE", serviceUrl, path, null, token);
    },

    /**
     * Upload a file (multipart/form-data, field "file", plus the other
     * fields) to a REST endpoint of the service; the CSRF token comes from
     * the OData service (required behind the approuter).
     */
    upload: function (serviceUrl, url, file, fields, token) {
      var headers = { "Accept": "application/json", "X-CSRF-Token": "Fetch", "Accept-Language": currentLanguage() };
      if (token) {
        headers.Authorization = "Bearer " + token;
      }
      var body = new FormData();
      Object.keys(fields || {}).forEach(function (name) {
        if (fields[name] !== "" && fields[name] !== undefined && fields[name] !== null) {
          body.append(name, fields[name]);
        }
      });
      body.append("file", file, file.name);
      return fetch(serviceUrl, { method: "HEAD", headers: headers, credentials: "same-origin" }).then(function (head) {
        headers["X-CSRF-Token"] = head.headers.get("X-CSRF-Token") || "unsafe";
        return fetch(url, { method: "POST", headers: headers, body: body, credentials: "same-origin" });
      }).then(function (response) {
        return response.json().catch(function () { return {}; }).then(function (json) {
          if (!response.ok) {
            var error = new Error((json.error && json.error.message) || response.statusText);
            error.status = response.status;
            throw error;
          }
          return json;
        });
      });
    },

    /** A changing OData request with a CSRF token (fetched first; required behind the approuter). */
    modify: function (method, serviceUrl, path, payload, token) {
      var headers = { "Accept": "application/json", "Content-Type": "application/json", "X-CSRF-Token": "Fetch",
        "Accept-Language": currentLanguage() };
      if (token) {
        headers.Authorization = "Bearer " + token;
      }
      return fetch(serviceUrl, { method: "HEAD", headers: headers, credentials: "same-origin" }).then(function (head) {
        headers["X-CSRF-Token"] = head.headers.get("X-CSRF-Token") || "unsafe";
        return fetch(serviceUrl.replace(/\/$/, "") + path, {
          method: method, headers: headers, body: payload ? JSON.stringify(payload) : undefined, credentials: "same-origin"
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
        // the tenant registry lives in the provider tenant (the default tenant of the service)
        isProvider: has("Admin") && (user.tenant || config.defaultTenant || "") === (config.defaultTenant || ""),
        canManage: has("Manage"),
        canDeploy: has("Deploy") || has("Manage"), // Manage implies Deploy
        token: (session && session.token) || "",
        expiresAt: (session && session.expiresAt) || 0
      });
    }
  };
});
