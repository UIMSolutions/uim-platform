sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** The KPIs of the Statistics singleton shown on the overview. */
  var KPIS = ["pendingTasks", "inProgressTasks", "printedLast24h", "failedTasks", "queues", "pausedQueues", "printers",
    "unavailablePrinters", "activeClients", "documents", "users", "lockedUsers", "warningsLast24h"];

  var TASK_STATUSES = ["pending", "fetched", "processing", "printed", "failed", "cancelled"];
  var QUEUE_STATUSES = ["active", "paused", "inactive"];
  var PRINTER_STATUSES = ["online", "offline", "error", "maintenance", "unknown"];
  var PROTOCOLS = ["ipp", "ipps", "lpd", "raw-socket", "cups", "usb", "virtual"];
  var FORMATS = ["pdf", "postscript", "pcl", "zpl", "png", "jpeg", "tiff", "text", "html", "raw"];
  var PAPER_FORMATS = ["A4", "A3", "A5", "Letter", "Legal", "Label-4x6", "Label-2x1"];

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    KPIS: KPIS,
    TASK_STATUSES: TASK_STATUSES,

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs). List valued
     * members (formats, roles, scopes) are edited as comma separated text.
     */
    emptyForms: function () {
      return {
        queue: { id: "", name: "", description: "", status: "active", printerId: "", location: "", costCenter: "",
          paperFormat: "A4", isDefault: false, maxRetries: 3, retentionDays: 7, edit: false },
        printer: { id: "", name: "", description: "", status: "unknown", protocol: "ipp", host: "", port: 0, queueName: "",
          location: "", model: "", vendor: "", supportedFormats: "", supportedPaperFormats: "", colorCapable: false,
          duplexCapable: false, clientId: "", edit: false },
        client: { id: "", name: "", description: "", clientVersion: "", hostName: "", ipAddress: "", osType: "",
          osVersion: "", edit: false },
        document: { id: "", fileName: "", mimeType: "", format: "", description: "", content: "", storageUri: "",
          expiresAt: "", sizeBytes: 0, edit: false },
        task: { id: "", jobName: "", queueId: "", documentId: "", senderApplication: "", copies: 1, paperFormat: "",
          colorPrint: false, duplexPrint: false, tray: "", priority: 5, edit: false },
        print: { fileName: "", mimeType: "", content: "", description: "", sizeBytes: 0, queueId: "", jobName: "",
          copies: 1, paperFormat: "", colorPrint: false, duplexPrint: false, tray: "", priority: 5, edit: false },
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "PrintUser", locked: false, edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, profile. */
    createViewModel: function () {
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        tab: "",
        taskStatus: "",
        taskQueue: "",
        logSeverity: "",
        logCategory: "",
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        token: { clientId: "", token: "" },
        lists: {
          taskStatuses: items(TASK_STATUSES),
          queueStatuses: items(QUEUE_STATUSES),
          printerStatuses: items(PRINTER_STATUSES),
          protocols: items(PROTOCOLS),
          formats: items(FORMATS),
          paperFormats: items(PAPER_FORMATS)
        },
        form: this.emptyForms()
      });
    },

    /** "a, b; c" → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
    },

    /** Path of an entity with a string key: "/Tasks('t')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
