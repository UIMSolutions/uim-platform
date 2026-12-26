sap.ui.define([
  "sap/base/i18n/Localization",
  "sap/ui/core/Theming",
  "sap/ui/Device"
], function (Localization, Theming, Device) {
  "use strict";

  var KEY = "uim.kyma.preferences";
  var LANGUAGES = ["en", "de", "fr", "es", "ja", "tr"];

  function browserLanguage() {
    var sLanguage = (Localization.getLanguage() || "en").slice(0, 2).toLowerCase();
    return LANGUAGES.indexOf(sLanguage) >= 0 ? sLanguage : "en";
  }

  /** Language, theme, density and polling: kept in the browser, and with the built-in login also in the user account. */
  return {
    load: function () {
      var oStored = {};
      try {
        oStored = JSON.parse(window.localStorage.getItem(KEY)) || {};
      } catch (e) { /* storage blocked or damaged: defaults */ }
      return Object.assign({ language: browserLanguage(), theme: "sap_horizon", density: "auto", pollSeconds: "60" }, oStored);
    },

    save: function (oPreferences) {
      try {
        window.localStorage.setItem(KEY, JSON.stringify(oPreferences));
      } catch (e) { /* storage blocked: valid for this page only */ }
    },

    apply: function (oPreferences) {
      if (Localization.getLanguage().slice(0, 2) !== oPreferences.language) {
        Localization.setLanguage(oPreferences.language);
      }
      if (Theming.getTheme() !== oPreferences.theme) {
        Theming.setTheme(oPreferences.theme);
      }
    },

    densityClass: function (sDensity) {
      var bCozy = sDensity === "cozy" || (sDensity !== "compact" && Device.support.touch);
      return bCozy ? "sapUiSizeCozy" : "sapUiSizeCompact";
    }
  };
});
