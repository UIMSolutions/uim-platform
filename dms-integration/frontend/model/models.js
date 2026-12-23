sap.ui.define([
  "sap/ui/model/json/JSONModel",
  "sap/ui/Device"
], function (JSONModel, Device) {
  "use strict";

  /** Value lists of the selects: the domain enumerations of the backend (domain/enumerations/dms.d). */
  var LISTS = {
    repositoryTypes: ["managed", "sharepoint", "googleWorkspace", "openText", "s4hanaDms", "external", "other"],
    repositoryStates: ["active", "maintenance", "inactive"],
    cmisVersions: ["none", "1.0", "1.1"],
    folderTypes: ["standard", "system", "archive", "inbox"],
    documentTypes: ["generic", "contract", "invoice", "specification", "drawing", "report", "policy", "image"],
    documentStates: ["draft", "active", "obsolete", "archived"],
    confidentialities: ["public", "internal", "confidential", "strictlyConfidential"],
    principalTypes: ["user", "group", "role", "everyone"],
    permissionLevels: ["read", "write", "delete", "all"],
    severities: ["error", "warning", "info"],
    plans: ["free", "standard", "enterprise"],
    tenantStates: ["active", "suspended"]
  };

  /**
   * The entity sets of the document management: search hit type, list
   * page, title of one object and edit dialog.
   */
  var ENTITIES = {
    Repositories: { type: "repository", route: "repositories", title: "repository", dialog: "repository" },
    Folders: { type: "folder", route: "folders", title: "folder", dialog: "folder" },
    Documents: { type: "document", route: "documents", title: "document", dialog: "document" },
    Permissions: { type: "permission", route: "permissions", title: "permission", dialog: "permission" }
  };

  /** Attributes whose values are enumerations (translated in the details). */
  var ENUM_ATTRIBUTES = ["status", "repositoryType", "cmisVersion", "folderType", "documentType", "confidentiality",
    "principalType", "level", "targetKind"];

  /** References and the member with the name of what they refer to. */
  var REFERENCES = { repositoryId: "repositoryName", folderId: "folderPath", parentFolderId: "parentFolderName",
    documentId: "documentName" };

  /** Internal members that the details do not show. */
  var HIDDEN = ["tenantId", "lastError", "contentFileId", "majorVersion", "minorVersion", "checksum"];

  function items(values) {
    return values.map(function (v) { return { key: v }; });
  }

  return {
    LISTS: LISTS,
    ENTITIES: ENTITIES,
    ENUM_ATTRIBUTES: ENUM_ATTRIBUTES,

    /** The entity of a search hit or notification type ("document"), or undefined. */
    entityOf: function (type) {
      return Object.keys(ENTITIES).map(function (set) { return ENTITIES[set]; })
        .filter(function (e) { return e.type === type; })[0];
    },

    /** Members of a row for the details: no text blocks, no empty values, names instead of their ids. */
    detailMembers: function (row) {
      return Object.keys(row).filter(function (name) {
        var value = row[name];
        if (name.charAt(0) === "@" || HIDDEN.indexOf(name) >= 0) { // lastError: the text block of the details
          return false;
        }
        if (value === null || value === undefined || value === "" || (Array.isArray(value) && value.length === 0)) {
          return false;
        }
        // "tagsText" next to "tags": the list is shown once
        var base = /Text$/.test(name) ? name.slice(0, -4) : "";
        if (base && Array.isArray(row[base])) {
          return false;
        }
        return !(REFERENCES[name] && row[REFERENCES[name]]);
      });
    },

    createDeviceModel: function () {
      var model = new JSONModel(Device);
      model.setDefaultBindingMode("OneWay");
      return model;
    },

    /** The filters of the list pages (property → value). */
    emptyFilters: function () {
      return {
        repositories: { repositoryType: "", status: "" },
        folders: { repositoryId: "", folderType: "" },
        documents: { repositoryId: "", folderId: "", documentType: "", status: "", confidentiality: "" },
        permissions: { repositoryId: "", principalType: "", level: "" }
      };
    },

    /**
     * Empty forms of the dialogs (the keys of model/dialogs) with the
     * defaults of the backend. Tags and MIME types are edited as text
     * "a, b", the roles of a user and the scopes of a role as text "a, b".
     * Passwords are write-only: empty keeps the stored value. Capacities
     * are entered in MB.
     */
    emptyForms: function () {
      return {
        // content (Write / Manage)
        repository: { id: "", name: "", description: "", repositoryType: "managed", status: "active", cmisVersion: "none",
          externalUrl: "", externalRepositoryId: "", technicalUser: "", versioningEnabled: true, encryptionEnabled: false,
          fullTextSearchEnabled: false, isDefault: false, capacityMb: "", allowedMimeTypes: "", edit: false },
        folder: { id: "", repositoryId: "", parentFolderId: "", name: "", description: "", folderType: "standard",
          inheritPermissions: true, isReadOnly: false, edit: false },
        document: { id: "", repositoryId: "", folderId: "", name: "", description: "", documentType: "generic",
          confidentiality: "internal", language: "", tags: "", externalId: "", validFrom: "", validTo: "", edit: false },
        permission: { id: "", target: "folder", repositoryId: "", folderId: "", documentId: "", principalType: "user",
          principalId: "", level: "read", validTo: "", description: "", edit: false },
        checkin: { id: "", name: "", major: false, comment: "" },
        upload: { id: "", name: "", fileName: "", file: null },
        // identity and access management, tenants (Admin)
        user: { id: "", displayName: "", email: "", language: "en", password: "", roles: "Viewer", locked: false,
          edit: false },
        role: { id: "", name: "", description: "", scopes: "Read", edit: false },
        tenant: { id: "", name: "", description: "", plan: "standard", status: "active", adminUser: "",
          adminPassword: "", contactEmail: "", maxRepositories: "", maxDocuments: "", maxUsers: "",
          edit: false }
      };
    },

    /** UI state: page, tab, filters, dialog forms, value lists, header (search, notifications), profile, settings. */
    createViewModel: function () {
      var lists = {};
      Object.keys(LISTS).forEach(function (k) { lists[k] = items(LISTS[k]); });
      return new JSONModel({
        busy: false,
        page: "overview",
        pageTitle: "",
        helpTopic: "start",
        tab: "",
        filters: this.emptyFilters(),
        logSeverity: "",
        logCategory: "",
        // the details dialog
        details: { set: "", id: "", dialog: "", status: "", title: "", rows: [], content: "", contentLabel: "",
          checkedOut: false, checkedOutBy: "", hasContent: false, versions: [], permissions: [] },
        // header
        search: { term: "", hits: [], busy: false },
        notifications: { items: [], unread: 0, loaded: false, error: "" },
        version: "",
        // user menu
        password: { current: "", next: "", repeat: "" },
        profile: { displayName: "", email: "", language: "en" },
        settings: {},
        lists: lists,
        form: this.emptyForms()
      });
    },

    /** "a, b; c" or lines → ["a", "b", "c"] (short lists). */
    list: function (text) {
      if (Array.isArray(text)) {
        return text;
      }
      return String(text || "").split(/[\n,;]/).map(function (s) { return s.trim(); }).filter(Boolean);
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

    /** Path of an entity with a string key: "/Documents('it''s')" */
    entityPath: function (set, key) {
      return "/" + set + "('" + String(key).replace(/'/g, "''") + "')";
    }
  };
});
