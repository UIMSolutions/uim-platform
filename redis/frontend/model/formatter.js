sap.ui.define([
  "sap/ui/core/format/DateFormat",
  "sap/ui/core/format/NumberFormat"
], function (DateFormat, NumberFormat) {
  "use strict";

  var dateTime = DateFormat.getDateTimeInstance({ style: "medium" });
  var relative = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto" });
  var date = DateFormat.getDateInstance({ style: "medium" });
  var integer = NumberFormat.getIntegerInstance({ groupingEnabled: true });
  var decimal = NumberFormat.getFloatInstance({ groupingEnabled: true, maxFractionDigits: 3 });

  /** Status value → sap.ui.core.ValueState / IndicationColor */
  var STATES = {
    // master data
    active: "Success", inactive: "Warning", suspended: "Error",
    // documents: open → Information, running → Warning, done → Success
    draft: "None", created: "None", planned: "Information", released: "Information", queued: "Information",
    picking: "Warning", packed: "Information", inProgress: "Warning", inTransit: "Warning",
    shipped: "Success", delivered: "Success", completed: "Success", confirmed: "Success", cancelled: "Error",
    // log severities
    info: "Information", warning: "Warning", error: "Error"
  };

  var ICONS = {
    active: "sap-icon://status-positive", inactive: "sap-icon://status-inactive", suspended: "sap-icon://locked",
    draft: "sap-icon://request", created: "sap-icon://create", planned: "sap-icon://appointment-2",
    released: "sap-icon://open-command-field", queued: "sap-icon://queue", picking: "sap-icon://cart",
    packed: "sap-icon://product", inProgress: "sap-icon://process", inTransit: "sap-icon://shipping-status",
    shipped: "sap-icon://shipping-status", delivered: "sap-icon://accept", completed: "sap-icon://accept",
    confirmed: "sap-icon://accept", cancelled: "sap-icon://decline",
    // transport modes
    road: "sap-icon://car-rental", rail: "sap-icon://passenger-train", sea: "sap-icon://shipping-status",
    air: "sap-icon://flight", inlandWaterway: "sap-icon://shipping-status",
    // directions
    outbound: "sap-icon://journey-depart", inbound: "sap-icon://journey-arrive",
    // location types
    warehouse: "sap-icon://building", distributionCenter: "sap-icon://retail-store", plant: "sap-icon://factory",
    hub: "sap-icon://overview-chart", port: "sap-icon://map-2", customer: "sap-icon://customer",
    supplier: "sap-icon://supplier"
  };

  /**
   * A number from a binding: OData V4 property bindings take their type from
   * $metadata, so composite bindings hand formatters the formatted text
   * ("6,000" for Edm.Double, "1.234" in German); null for empty values.
   */
  function num(value) {
    if (value === undefined || value === null || value === "") {
      return null;
    }
    if (typeof value === "number") {
      return value;
    }
    var n = decimal.parse(String(value));
    return isNaN(n) ? Number(value) : n;
  }

  /** KPIs that are good news when non-zero, and those that need attention. */
  var GOOD_KPIS = ["confirmedTasksLast24h", "activeCarriers", "warehouses"];
  var ERROR_KPIS = ["overdueDeliveries", "lockedUsers"];
  var CRITICAL_KPIS = ["warningsLast24h"];

  return {
    state: function (value) {
      return STATES[value] || "None";
    },

    icon: function (value) {
      return ICONS[value] || "";
    },

    /** Value → translated text ("enum_inTransit", "enum_distributionCenter"), the value itself if unknown. */
    enumText: function (value) {
      if (value === undefined || value === null || value === "") {
        return "";
      }
      var bundle = this && this.getOwnerComponent ? this.getOwnerComponent().getModel("i18n").getResourceBundle() : null;
      var key = "enum_" + value;
      if (bundle && bundle.hasText && bundle.hasText(key)) {
        return bundle.getText(key);
      }
      return String(value);
    },

    dateTime: function (value) {
      if (!value) {
        return "";
      }
      var d = new Date(value);
      return isNaN(d.getTime()) ? "" : dateTime.format(d);
    },

    relativeTime: function (value) {
      if (!value) {
        return "";
      }
      var d = new Date(value);
      return isNaN(d.getTime()) ? "" : relative.format(d);
    },

    count: function (value) {
      var n = num(value);
      return n === null ? "" : integer.format(n);
    },


    /** NumericContent colour of a KPI: overdue deliveries, warnings and locks stand out. */
    kpiColor: function (kpi, value) {
      if (!num(value)) {
        return "Neutral";
      }
      if (ERROR_KPIS.indexOf(kpi) >= 0) {
        return "Error";
      }
      if (CRITICAL_KPIS.indexOf(kpi) >= 0) {
        return "Critical";
      }
      return GOOD_KPIS.indexOf(kpi) >= 0 ? "Good" : "Neutral";
    },

    /** 1234.5 → "1,234.5" (quantities, weights, volumes); empty for null. */
    quantity: function (value) {
      var n = num(value);
      return n === null ? "" : decimal.format(n);
    },

    /** Quantity with its unit: "12 PC" */
    quantityUnit: function (value, unit) {
      var n = num(value);
      var q = n === null ? "" : decimal.format(n);
      return q ? q + (unit ? " " + unit : "") : "";
    },

    /** Weight and volume: "1,170 kg · 9.5 m³"; empty parts left out. */
    load: function (weightKg, volumeM3) {
      var parts = [];
      var w = num(weightKg);
      var v = num(volumeM3);
      if (w) {
        parts.push(decimal.format(w) + " kg");
      }
      if (v) {
        parts.push(decimal.format(v) + " m³");
      }
      return parts.join(" · ");
    },

    /** "origin → destination" */
    route: function (from, to) {
      if (!from && !to) {
        return "";
      }
      return (from || "?") + " → " + (to || "?");
    },

    /** Planned date text (ISO date or timestamp) → localized; other texts as they are. */
    plannedDate: function (value) {
      if (!value) {
        return "";
      }
      if (/^\d{4}-\d{2}-\d{2}$/.test(value)) {
        var parts = value.split("-");
        return date.format(new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2])));
      }
      var d = new Date(value);
      return isNaN(d.getTime()) ? String(value) : dateTime.format(d);
    },

    /** "Street 1, 12345 City, DE" (empty parts left out) */
    address: function (street, postalCode, city, country) {
      var place = [postalCode, city].filter(Boolean).join(" ");
      return [street, place, country].filter(Boolean).join(", ");
    },

    /** Progress in percent as a number (ProgressIndicator), 0 if empty. */
    percent: function (value) {
      return num(value) || 0;
    },

    /** "done / all": confirmed or cancelled tasks of all tasks. */
    progressText: function (total, open) {
      var t = num(total) || 0;
      return (t - (num(open) || 0)) + " / " + t;
    },

    /** A task difference (confirmed − planned) as a signed text, "" without one. */
    difference: function (value) {
      var v = num(value);
      if (!v) {
        return "";
      }
      return (v > 0 ? "+" : "") + decimal.format(v);
    },

    /** "a, b" → ["a", "b"] (MultiComboBox selectedKeys from a form text) */
    splitList: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** ["a", "b"] → "a, b" */
    join: function (values) {
      return Array.isArray(values) ? values.join(", ") : (values || "");
    },

    /** Pretty print a JSON text (log details); the text itself if it is no JSON. */
    prettyJson: function (text) {
      if (!text) {
        return "";
      }
      try {
        return JSON.stringify(JSON.parse(text), null, 2);
      } catch (e) {
        return String(text);
      }
    }
  };
});
