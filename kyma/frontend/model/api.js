sap.ui.define([], function () {
  "use strict";

  // Next to the app, wherever the page that shows it is located
  var ROOT = sap.ui.require.toUrl("uim/kyma/api/v1/");
  var sCsrfToken = "";
  var fnUnauthorized = null;

  function send(sMethod, sPath, oBody, bRetried) {
    var bRead = sMethod === "GET";
    var mHeaders = { Accept: "application/json" };
    if (bRead) {
      mHeaders["X-CSRF-Token"] = "Fetch"; // answered by the approuter, ignored by the backend
    } else if (sCsrfToken) {
      mHeaders["X-CSRF-Token"] = sCsrfToken;
    }
    if (oBody !== undefined) {
      mHeaders["Content-Type"] = "application/json";
    }
    return fetch(ROOT + sPath, {
      method: sMethod,
      headers: mHeaders,
      credentials: "same-origin",
      body: oBody === undefined ? undefined : JSON.stringify(oBody)
    }).then(function (oResponse) {
      var sToken = oResponse.headers.get("X-CSRF-Token");
      if (sToken && sToken.toLowerCase() === "required" && !bRetried) {
        return send("GET", "session").then(function () { return send(sMethod, sPath, oBody, true); });
      }
      if (sToken && sToken.toLowerCase() !== "required") {
        sCsrfToken = sToken;
      }
      return oResponse.text().then(function (sText) {
        var oJson = null;
        try {
          oJson = sText ? JSON.parse(sText) : null;
        } catch (e) { /* e.g. an HTML error page of a proxy */ }
        if (oResponse.ok) {
          return oJson;
        }
        var oDetails = (oJson && oJson.error) || {};
        var oError = new Error(oDetails.message || oResponse.statusText || String(oResponse.status));
        oError.status = oResponse.status;
        oError.code = oDetails.code || "";
        if (oError.status === 401 && fnUnauthorized && sPath !== "session/login") {
          fnUnauthorized();
        }
        throw oError;
      });
    });
  }

  /** Client of the REST API; failed calls reject with an Error with `status` and `code`. */
  return {
    get: function (sPath) { return send("GET", sPath); },
    post: function (sPath, oBody) { return send("POST", sPath, oBody || {}); },
    patch: function (sPath, oBody) { return send("PATCH", sPath, oBody); },
    remove: function (sPath) { return send("DELETE", sPath); },
    /** Called when a request is refused because the session ended. */
    onUnauthorized: function (fn) { fnUnauthorized = fn; }
  };
});
