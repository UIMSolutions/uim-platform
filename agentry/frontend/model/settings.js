sap.ui.define([
  "sap/ui/core/Theming",
  "sap/ui/Device"
], function (Theming, Device) {
  "use strict";

  /**
   * Personal settings of this browser (localStorage). index.html reads
   * language and theme from here before UI5 starts, so the page never flickers.
   */
  var KEY = "uim.agentry.settings";
  var LANGUAGE_KEY = "uim.agentry.language";
  var LANGUAGES = ["en", "de", "fr", "es", "ja", "tr"]; // see also index.html and manifest.json
  var OPTIONS = {
    theme: ["sap_fiori_3", "sap_fiori_3_dark", "sap_horizon", "sap_horizon_dark", "sap_fiori_3_hcb"],
    density: ["auto", "compact", "cozy"],
    startPage: ["overview", "apps", "devices", "syncs", "transactions", "deployments"],
    pollSeconds: ["0", "30", "60", "300"]
  };
  var DEFAULTS = { theme: "sap_fiori_3", density: "auto", startPage: "overview", pollSeconds: "60" };

  function sanitize(oValue) {
    var oResult = {};
    Object.keys(DEFAULTS).forEach(function (k) {
      var v = String((oValue || {})[k]);
      oResult[k] = OPTIONS[k].indexOf(v) >= 0 ? v : DEFAULTS[k];
    });
    return oResult;
  }

  function store(sKey, sValue) {
    try {
      window.localStorage.setItem(sKey, sValue);
    } catch (e) { /* private mode: this page only */ }
  }

  return {
    OPTIONS: OPTIONS,
    LANGUAGES: LANGUAGES,
    sanitize: sanitize,

    load: function () {
      try {
        return sanitize(JSON.parse(window.localStorage.getItem(KEY) || "null"));
      } catch (e) {
        return sanitize(null);
      }
    },

    save: function (oValue) {
      var o = sanitize(oValue);
      store(KEY, JSON.stringify(o));
      return o;
    },

    densityClass: function (sDensity, bTouch) {
      var s = sDensity === "auto" ? (bTouch ? "cozy" : "compact") : sDensity;
      return s === "cozy" ? "sapUiSizeCozy" : "sapUiSizeCompact";
    },

    /** Theme and density of the whole page, dialogs and popovers included. */
    apply: function (oValue) {
      if (Theming.getTheme() !== oValue.theme) {
        Theming.setTheme(oValue.theme);
      }
      document.body.classList.remove("sapUiSizeCompact", "sapUiSizeCozy");
      document.body.classList.add(this.densityClass(oValue.density, Device.support.touch));
    },

    getLanguage: function () {
      var sLanguage = document.documentElement.lang.slice(0, 2);
      return LANGUAGES.indexOf(sLanguage) >= 0 ? sLanguage : "en";
    },

    /** Store the language and restart the app with it; the session is kept. */
    switchLanguage: function (sLanguage) {
      if (sLanguage !== this.getLanguage()) {
        store(LANGUAGE_KEY, sLanguage);
        window.location.reload();
        return true;
      }
      store(LANGUAGE_KEY, sLanguage);
      return false;
    }
  };
});
