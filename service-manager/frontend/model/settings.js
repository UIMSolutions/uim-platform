sap.ui.define([
  "sap/ui/core/Theming",
  "sap/ui/Device"
], function (Theming, Device) {
  "use strict";

  /**
   * Personal settings of this browser: theme, content density, how often
   * the notifications are refreshed and the start page. They are kept in
   * localStorage (not in the profile) and applied before the first page shows.
   */
  var KEY = "uim.servicemanager.settings";
  var THEMES = ["sap_fiori_3", "sap_fiori_3_dark", "sap_horizon", "sap_horizon_dark", "sap_fiori_3_hcb"];
  var DENSITIES = ["auto", "compact", "cozy"];
  var POLLING = [0, 30, 60, 300];
  var START_PAGES = ["overview", "instances", "bindings", "catalog", "brokers", "platforms", "operations"];
  var DEFAULTS = { theme: "sap_fiori_3", density: "auto", pollSeconds: 60, startPage: "overview" };

  function sanitize(value) {
    var v = Object.assign({}, DEFAULTS, value || {});
    v.pollSeconds = Number(v.pollSeconds);
    return {
      theme: THEMES.indexOf(v.theme) >= 0 ? v.theme : DEFAULTS.theme,
      density: DENSITIES.indexOf(v.density) >= 0 ? v.density : DEFAULTS.density,
      pollSeconds: POLLING.indexOf(v.pollSeconds) >= 0 ? v.pollSeconds : DEFAULTS.pollSeconds,
      startPage: START_PAGES.indexOf(v.startPage) >= 0 ? v.startPage : DEFAULTS.startPage
    };
  }

  return {
    THEMES: THEMES,
    DENSITIES: DENSITIES,
    POLLING: POLLING,
    START_PAGES: START_PAGES,
    DEFAULTS: DEFAULTS,
    sanitize: sanitize,

    load: function () {
      try {
        return sanitize(JSON.parse(window.localStorage.getItem(KEY) || "null"));
      } catch (e) {
        return sanitize(null);
      }
    },

    save: function (value) {
      var v = sanitize(value);
      try {
        window.localStorage.setItem(KEY, JSON.stringify(v));
      } catch (e) { /* private mode: this page only */ }
      return v;
    },

    /** "auto": compact on devices with a mouse, cozy on touch devices. */
    densityClass: function (density, touch) {
      var d = density === "auto" ? (touch ? "cozy" : "compact") : density;
      return d === "cozy" ? "sapUiSizeCozy" : "sapUiSizeCompact";
    },

    /** Theme and density on the whole page (dialogs and popovers included). */
    apply: function (value) {
      var v = sanitize(value);
      if (Theming.getTheme() !== v.theme) {
        Theming.setTheme(v.theme);
      }
      var body = document.body;
      body.classList.remove("sapUiSizeCompact", "sapUiSizeCozy");
      body.classList.add(this.densityClass(v.density, Device.support.touch));
      return v;
    }
  };
});
