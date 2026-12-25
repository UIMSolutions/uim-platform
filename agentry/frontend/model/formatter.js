sap.ui.define([
  "sap/ui/core/library"
], function (coreLibrary) {
  "use strict";

  var ValueState = coreLibrary.ValueState;

  var SUCCESS = ["active", "published", "completed", "deployed", "applied", "sent"];
  var WARNING = ["draft", "pending", "inProgress", "deploying", "enrolled", "testing", "deprecated", "inactive", "suspended", "queued"];
  var ERROR = ["failed", "error", "withdrawn", "removed", "rolledBack"];

  /** Edm.Int64 arrives as number or (IEEE754Compatible) string — possibly grouped. */
  function toNumber(v) {
    if (typeof v === "number") {
      return v;
    }
    return Number(String(v || "0").replace(/[^0-9.\-]/g, "")) || 0;
  }

  var PLATFORMS = { ios: "iOS", android: "Android", windows: "Windows", web: "Web", cross: "Cross-Platform" };

  var formatter = {
    /** Any lifecycle status → semantic value state. */
    statusState: function (sStatus) {
      if (SUCCESS.indexOf(sStatus) >= 0) {
        return ValueState.Success;
      }
      if (WARNING.indexOf(sStatus) >= 0) {
        return ValueState.Warning;
      }
      if (ERROR.indexOf(sStatus) >= 0) {
        return ValueState.Error;
      }
      return ValueState.None;
    },

    /** camelCase enum member → "Camel Case" (s4hana → S4hana). */
    enumText: function (sValue) {
      if (!sValue) {
        return "";
      }
      var s = String(sValue).replace(/([a-z])([A-Z])/g, "$1 $2");
      return s.charAt(0).toUpperCase() + s.slice(1);
    },

    /** Platform → display name. */
    platformText: function (sPlatform) {
      return PLATFORMS[sPlatform] || formatter.enumText(sPlatform);
    },

    /** Platform → SAP icon. */
    platformIcon: function (sPlatform) {
      switch (sPlatform) {
        case "ios":
        case "android":
          return "sap-icon://iphone";
        case "windows":
          return "sap-icon://laptop";
        case "web":
          return "sap-icon://world";
        default:
          return "sap-icon://multiple-pie-chart";
      }
    },

    /** Byte count (Edm.Int64, may arrive as string) → "1.5 MiB". */
    bytes: function (vBytes) {
      var n = toNumber(vBytes);
      var aUnits = ["B", "KiB", "MiB", "GiB", "TiB"];
      var i = 0;
      while (n >= 1024 && i < aUnits.length - 1) {
        n /= 1024;
        i++;
      }
      return (i === 0 ? n : n.toFixed(1)) + " " + aUnits[i];
    },

    /** Sum of two Edm.Int64 values. */
    sum: function (a, b) {
      return toNumber(a) + toNumber(b);
    },

    /** Sum of two byte counts → "1.5 MiB". */
    bytesSum: function (a, b) {
      return formatter.bytes(formatter.sum(a, b));
    },

    /** "2026-12-25T10:00:00Z" → "5 minutes ago" in the language of the page. */
    relativeTime: function (sIso) {
      if (!sIso) {
        return "";
      }
      var iSeconds = Math.round((new Date(sIso).getTime() - Date.now()) / 1000);
      var aUnits = [["day", 86400], ["hour", 3600], ["minute", 60]];
      var oFormat = new Intl.RelativeTimeFormat(document.documentElement.lang || "en", { numeric: "auto" });
      for (var i = 0; i < aUnits.length; i++) {
        if (Math.abs(iSeconds) >= aUnits[i][1]) {
          return oFormat.format(Math.trunc(iSeconds / aUnits[i][1]), aUnits[i][0]);
        }
      }
      return oFormat.format(0, "minute");
    },

    /** Badge of the bell: nothing instead of "0". */
    badge: function (iUnread) {
      return iUnread > 0 ? (iUnread > 99 ? "99+" : String(iUnread)) : "";
    },

    join: function (aValues) {
      return (aValues || []).join(", ");
    }
  };

  return formatter;
});
