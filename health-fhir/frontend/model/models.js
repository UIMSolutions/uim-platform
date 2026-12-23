sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /**
   * Value lists of the selects: the FHIR R4 code systems the backend accepts
   * (domain/enumerations/clinical.d, also under "values" of /capabilities).
   */
  var LISTS = {
    gender: ["male", "female", "other", "unknown"],
    encounterStatus: ["planned", "arrived", "triaged", "in-progress", "onleave", "finished", "cancelled", "entered-in-error",
      "unknown"],
    encounterClass: ["AMB", "EMER", "FLD", "HH", "IMP", "ACUTE", "NONAC", "OBSENC", "PRENC", "SS", "VR"],
    clinicalStatus: ["active", "recurrence", "relapse", "inactive", "remission", "resolved"],
    verificationStatus: ["unconfirmed", "provisional", "differential", "confirmed", "refuted", "entered-in-error"],
    conditionCategory: ["problem-list-item", "encounter-diagnosis"],
    observationStatus: ["registered", "preliminary", "final", "amended", "corrected", "cancelled", "entered-in-error", "unknown"],
    observationCategory: ["vital-signs", "laboratory", "imaging", "procedure", "survey", "exam", "therapy", "activity",
      "social-history"],
    interpretation: ["N", "L", "H", "LL", "HH", "A", "AA", "POS", "NEG", "R", "S"],
    medicationStatus: ["active", "inactive", "entered-in-error"],
    medicationRequestStatus: ["active", "on-hold", "cancelled", "completed", "entered-in-error", "stopped", "draft", "unknown"],
    intent: ["proposal", "plan", "order", "original-order", "reflex-order", "filler-order", "instance-order", "option"],
    priority: ["routine", "urgent", "asap", "stat"],
    languages: ["en", "de"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /** The list filters of the pages: view model property → value list (first entry "": all). */
  var FILTERS = {
    patGender: "gender", encStatus: "encounterStatus", encClass: "encounterClass", condStatus: "clinicalStatus",
    condCategory: "conditionCategory", obsCategory: "observationCategory", obsStatus: "observationStatus",
    rxStatus: "medicationRequestStatus", rxPriority: "priority", medStatus: "medicationStatus"
  };

  /** Toggle filters: view model property → boolean property of the entity (pressed: only rows where it is true). */
  var FLAGS = { patActive: "active", encOpen: "open", condCurrent: "current", obsAbnormal: "abnormal",
    praActive: "active", orgActive: "active", medExpired: "expired" };

  /** The filters of a table: [filter property → entity property] and its toggle. */
  var TABLE_FILTERS = {
    patientsTable: { values: { patGender: "gender" }, flag: "patActive" },
    encountersTable: { values: { encStatus: "status", encClass: "encounterClass" }, flag: "encOpen" },
    conditionsTable: { values: { condStatus: "clinicalStatus", condCategory: "category" }, flag: "condCurrent" },
    observationsTable: { values: { obsCategory: "category", obsStatus: "status" }, flag: "obsAbnormal" },
    prescriptionsTable: { values: { rxStatus: "status", rxPriority: "priority" } },
    practitionersTable: { values: {}, flag: "praActive" },
    organizationsTable: { values: {}, flag: "orgActive" },
    medicationsTable: { values: { medStatus: "status" }, flag: "medExpired" }
  };

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    LISTS: LISTS,
    FILTERS: FILTERS,
    FLAGS: FLAGS,
    TABLE_FILTERS: TABLE_FILTERS,

    /** A JSON text of the backend → array (empty if it is no list). */
    jsonList: function (value) {
      if (Array.isArray(value)) {
        return value;
      }
      try {
        var list = JSON.parse(value || "[]");
        return Array.isArray(list) ? list : [];
      } catch (e) {
        return [];
      }
    },

    /** Is the text empty or valid JSON (an object or a list)? */
    isJson: function (text) {
      var t = String(text === undefined || text === null ? "" : text).trim();
      if (!t) {
        return true;
      }
      try {
        var v = JSON.parse(t);
        return typeof v === "object" && v !== null;
      } catch (e) {
        return false;
      }
    },

    /** Today as FHIR date ("2026-12-21") and now as FHIR dateTime with offset (for new records). */
    today: function (now) {
      var d = now || new Date();
      var pad = function (n) { return (n < 10 ? "0" : "") + n; };
      return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate());
    },

    now: function (now) {
      var d = now || new Date();
      var pad = function (n) { return (n < 10 ? "0" : "") + n; };
      var offset = -d.getTimezoneOffset();
      var sign = offset >= 0 ? "+" : "-";
      offset = Math.abs(offset);
      return this.today(d) + "T" + pad(d.getHours()) + ":" + pad(d.getMinutes()) + ":" + pad(d.getSeconds()) + sign +
        pad(Math.floor(offset / 60)) + ":" + pad(offset % 60);
    },

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). References are
     * kept as id and name (the name is shown, the id is sent); picked: the
     * name of the last chosen suggestion. The roles of a user and the scopes
     * of a role are edited as text "a, b". Passwords are write-only.
     */
    emptyForms: function () {
      var person = { id: "", family: "", givenNames: "", prefix: "", gender: "", birthDate: "", active: true,
        identifier: "", identifierSystem: "", phone: "", email: "", addressLine: "", postalCode: "", city: "", state: "",
        country: "", edit: false };
      var ref = function (form, names) {
        names.forEach(function (n) {
          form[n + "Id"] = "";
          form[n + "Name"] = "";
          form[n + "Picked"] = "";
        });
        return form;
      };
      return {
        patient: ref(Object.assign({}, person), ["generalPractitioner", "organization"]),
        practitioner: Object.assign({}, person, { qualification: "" }),
        organization: ref({ id: "", name: "", organizationType: "", active: true, identifier: "", identifierSystem: "",
          phone: "", email: "", addressLine: "", postalCode: "", city: "", state: "", country: "", edit: false }, ["partOf"]),
        medication: ref({ id: "", name: "", status: "active", codeSystem: "", code: "", form: "", ingredient: "",
          lotNumber: "", expiresAt: "", edit: false }, ["manufacturer"]),
        encounter: ref({ id: "", patientId: "", patientName: "", status: "in-progress", encounterClass: "AMB",
          encounterType: "", startsAt: "", endsAt: "", reason: "", edit: false }, ["practitioner", "organization"]),
        condition: ref({ id: "", patientId: "", patientName: "", name: "", codeSystem: "http://snomed.info/sct", code: "",
          clinicalStatus: "active", verificationStatus: "confirmed", category: "problem-list-item", severity: "",
          onsetAt: "", abatementAt: "", recordedAt: "", encounterId: "", note: "", edit: false }, ["practitioner"]),
        observation: ref({ id: "", patientId: "", patientName: "", name: "", codeSystem: "http://loinc.org", code: "",
          status: "final", category: "vital-signs", effectiveAt: "", value: "", unit: "", valueText: "", interpretation: "",
          referenceLow: "", referenceHigh: "", encounterId: "", note: "", edit: false }, ["practitioner"]),
        prescription: ref({ id: "", patientId: "", patientName: "", medicationText: "", dosage: "", status: "active",
          intent: "order", priority: "routine", doNotPerform: false, authoredAt: "", reason: "", encounterId: "", note: "",
          edit: false }, ["medication", "practitioner"]),
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxPatients: "", maxRecords: "", maxUsers: "", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, header (search, notifications), profile, settings. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) {
        lists[k] = items(LISTS[k]);
        lists[k + "Optional"] = items([""].concat(LISTS[k]));
      });
      var filterLists = {};
      var data = {
        busy: false,
        page: "overview",
        pageTitle: "",
        helpTopic: "start",
        tab: "",
        logSeverity: "",
        logCategory: "",
        // the patient page
        patient: { id: "", name: "" },
        encounterChoices: [],
        suggestions: [],
        json: { title: "", text: "" },
        // header
        search: { term: "", hits: [], busy: false },
        notifications: { items: [], unread: 0, loaded: false, error: "" },
        version: "",
        // user menu
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        settings: {},
        lists: lists,
        filterLists: filterLists,
        form: this.emptyForms()
      };
      Object.keys(FILTERS).forEach(function (k) {
        filterLists[k] = items([""].concat(LISTS[FILTERS[k]]));
        data[k] = "";
      });
      Object.keys(FLAGS).forEach(function (k) { data[k] = false; });
      return new JSONModel(data);
    },

    /** "a, b; c" or lines → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** One value per line (values may contain commas). */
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

    /** Path of an entity with a string key: "/Patients('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
