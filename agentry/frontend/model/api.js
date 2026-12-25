sap.ui.define([], function () {
  "use strict";

  /**
   * HTTP access to the service. Knows the session token (built-in login) or
   * the CSRF token of the approuter (SAP BTP). Errors are rejected as
   * {status, code, message}.
   */
  var TOKEN_KEY = "uim.agentry.token";
  var ODATA = "odata/v4/agentry/";
  var REST = "api/v1/agentry/";
  var sBase = sap.ui.require.toUrl("uim/agentry") + "/";
  var sToken = "";
  var sCsrf = "";
  var bBehindApprouter = false;
  var fnExpired = null;

  try {
    sToken = window.sessionStorage.getItem(TOKEN_KEY) || "";
  } catch (e) { /* private mode */ }

  function toError(oResponse, oBody) {
    var oError = (oBody && oBody.error) || {};
    var sMessage = typeof oError === "string" ? oError : oError.message;
    return {
      status: oResponse.status,
      code: oError.code || "",
      message: sMessage || (oBody && oBody.message) || oResponse.statusText || "HTTP " + oResponse.status
    };
  }

  function fetchCsrf() {
    if (!bBehindApprouter || sCsrf) {
      return Promise.resolve();
    }
    return fetch(sBase + "auth/me", { headers: { "X-CSRF-Token": "Fetch" }, credentials: "same-origin" })
      .then(function (oResponse) {
        sCsrf = oResponse.headers.get("X-CSRF-Token") || "";
      });
  }

  function send(sMethod, sPath, oBody, bRetried) {
    var bWrite = sMethod !== "GET";
    return (bWrite ? fetchCsrf() : Promise.resolve()).then(function () {
      var mHeaders = { "Accept": "application/json" };
      if (sToken) {
        mHeaders.Authorization = "Bearer " + sToken;
      }
      if (bWrite && sCsrf) {
        mHeaders["X-CSRF-Token"] = sCsrf;
      }
      if (oBody !== undefined) {
        mHeaders["Content-Type"] = "application/json";
      }
      return fetch(sBase + sPath, {
        method: sMethod,
        headers: mHeaders,
        credentials: "same-origin",
        cache: "no-store",
        body: oBody === undefined ? undefined : JSON.stringify(oBody)
      });
    }).then(function (oResponse) {
      if (oResponse.status === 403 && bWrite && bBehindApprouter && !bRetried
        && /required/i.test(oResponse.headers.get("X-CSRF-Token") || "")) {
        sCsrf = "";
        return send(sMethod, sPath, oBody, true);
      }
      return oResponse.text().then(function (sText) {
        var oResult = null;
        try {
          oResult = sText ? JSON.parse(sText) : null;
        } catch (e) { /* not JSON, e.g. an error page of a proxy */ }
        if (oResponse.ok) {
          return oResult;
        }
        var oError = toError(oResponse, oResult);
        if (oResponse.status === 401 && fnExpired && sPath !== "auth/login") {
          fnExpired(oError);
          oError.handled = true;
        }
        throw oError;
      });
    }, function () {
      throw { status: 0, code: "Offline", message: "" };
    });
  }

  function key(sSet, sId) {
    return ODATA + sSet + "('" + encodeURIComponent(String(sId).replace(/'/g, "''")) + "')";
  }

  return {
    get: function (sPath) { return send("GET", sPath); },
    post: function (sPath, oBody) { return send("POST", sPath, oBody || {}); },
    patch: function (sPath, oBody) { return send("PATCH", sPath, oBody); },
    del: function (sPath) { return send("DELETE", sPath); },

    // OData
    list: function (sSet, sQuery) {
      return send("GET", ODATA + sSet + (sQuery ? "?" + sQuery : "")).then(function (o) { return o.value; });
    },
    read: function (sSet, sId) { return send("GET", key(sSet, sId)); },
    create: function (sSet, oData) { return send("POST", ODATA + sSet, oData); },
    update: function (sSet, sId, oData) { return send("PATCH", key(sSet, sId), oData); },
    remove: function (sSet, sId) { return send("DELETE", key(sSet, sId)); },
    action: function (sName, oParams) { return send("POST", ODATA + sName, oParams); },

    // header services
    search: function (sQuery, iTop) {
      return send("GET", REST + "search?top=" + (iTop || 20) + "&q=" + encodeURIComponent(sQuery)).then(function (o) { return o.hits; });
    },
    notifications: function () { return send("GET", REST + "notifications"); },
    markRead: function (aIds) { return send("POST", REST + "notifications/read", { ids: aIds || [] }); },
    dismiss: function (sId) { return send("DELETE", REST + "notifications/" + encodeURIComponent(sId)); },
    clientConfiguration: function (sDevice) { return send("GET", REST + "client/" + encodeURIComponent(sDevice)); },

    serviceUrl: sBase + ODATA,
    getToken: function () { return sToken; },
    setToken: function (sNew) {
      sToken = sNew || "";
      try {
        if (sToken) {
          window.sessionStorage.setItem(TOKEN_KEY, sToken);
        } else {
          window.sessionStorage.removeItem(TOKEN_KEY);
        }
      } catch (e) { /* private mode: until the page is reloaded */ }
    },
    setBehindApprouter: function (b) { bBehindApprouter = b; },
    /** Called when the server no longer accepts the session. */
    onExpired: function (fn) { fnExpired = fn; }
  };
});
