sap.ui.define([], function () {
  "use strict";

  /**
   * All maintained resources: navigation, table columns, form fields and
   * lifecycle actions. The generic Resource view renders them.
   *
   * column: f field (or parts), l label, t type (text, enum, status, platform,
   *         bool, date, list, ref, progress, sum, bytes), sub second line,
   *         w "Tablet"|"Desktop" (minimum width, else pop-in)
   * field:  f, l, t (text, area, bool, select, multi, ref, number, password, email),
   *         req, createOnly, options, set + text (ref), v default, hint
   * action: name (OData action), text, icon, when (allowed statuses), params,
   *         confirm (text key), ask (field to enter), scope
   */
  var APP = { l: "colApplication", t: "ref", set: "MobileApplications", text: "name" };
  function ref(sField, oRef, oMore) {
    return Object.assign({ f: sField }, oRef, oMore);
  }
  var DEVICE = { l: "colDevice", t: "ref", set: "Devices", text: "deviceName" };
  var PLATFORMS = ["android", "ios", "windows", "web", "cross"];
  var SCOPES = ["tenant", "group", "device"];
  var CHANGED = { f: "updatedAt", l: "colChanged", t: "date", w: "Desktop" };

  var SAMPLES = {
    module: {},
    object: { keyProperty: "id", properties: [{ name: "id", type: "string" }, { name: "description", type: "string" }] },
    transaction: { object: "WorkOrder", operation: "edit", properties: ["description"] },
    fetch: { object: "WorkOrder", steps: ["LoadOrders"] },
    action: { steps: [{ transaction: "EditWorkOrder" }] },
    screenSet: { object: "WorkOrder", screens: [{ name: "List", type: "list" }] },
    rule: { expression: "object.status == 'open'" },
    report: { object: "WorkOrder" },
    step: { connection: "java", source: "com.example.LoadOrders" },
    dataTable: { keyField: "code", fields: ["code", "text"] },
    complexTable: { keyField: "material", fields: ["material", "plant", "stock"] },
    style: { bold: true, color: "#0a6ed1" },
    globalSetting: { value: "30" }
  };

  var aResources = [
    // ── develop ───────────────────────────────────────────────────────────
    { key: "apps", set: "MobileApplications", group: "develop", icon: "sap-icon://iphone", create: "newApp", order: "name", name: "name",
      columns: [
        { f: "name", sub: "packageName", l: "colName" },
        { f: "platform", l: "colPlatform", t: "platform", w: "Tablet" },
        { f: "vendor", l: "colVendor", w: "Desktop" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "offlineCapable", l: "colOffline", t: "bool", w: "Desktop" },
        { f: "pushNotificationsEnabled", l: "colPush", t: "bool", w: "Desktop" },
        CHANGED
      ],
      fields: [
        { f: "name", l: "colName", req: true },
        { f: "packageName", l: "colPackage", req: true, hint: "com.example.app" },
        { f: "platform", l: "colPlatform", t: "select", options: PLATFORMS },
        { f: "vendor", l: "colVendor" },
        { f: "category", l: "colCategory" },
        { f: "contactEmail", l: "colEmail", t: "email" },
        { f: "minOsVersion", l: "colMinOs" },
        { f: "description", l: "colDescription", t: "area" },
        { f: "offlineCapable", l: "colOffline", t: "bool", v: true },
        { f: "pushNotificationsEnabled", l: "colPush", t: "bool" }
      ],
      actions: [
        { name: "SetMobileApplicationStatus", params: { status: "active" }, text: "activate", icon: "sap-icon://activate", when: ["draft", "deprecated"] },
        { name: "SetMobileApplicationStatus", params: { status: "deprecated" }, text: "deprecate", when: ["active"] },
        { name: "SetMobileApplicationStatus", params: { status: "archived" }, text: "archive", confirm: "confirmArchive", when: ["draft", "active", "deprecated"] }
      ] },

    { key: "definitions", set: "AppDefinitions", group: "develop", icon: "sap-icon://document-text", create: "newDefinition", order: "name", name: "name",
      columns: [
        { f: "name", sub: "description", l: "colName" },
        ref("applicationId", APP, { w: "Tablet" }),
        { f: "definitionFormat", l: "colFormat", w: "Desktop" },
        { f: "schemaVersion", l: "colSchema", w: "Desktop" },
        { f: "validationPassed", l: "colValid", t: "bool", w: "Tablet" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "publishedAt", l: "colPublished", t: "date", w: "Desktop" }
      ],
      fields: [
        ref("applicationId", APP, { req: true, createOnly: true }),
        { f: "name", l: "colName", req: true },
        { f: "description", l: "colDescription", t: "area" },
        { f: "definitionFormat", l: "colFormat", t: "select", options: ["json", "xml"] },
        { f: "schemaVersion", l: "colSchema", v: "1.0" },
        { f: "targetPlatform", l: "colPlatform" },
        { f: "businessObjectModel", l: "colBom" },
        { f: "definitionContent", l: "colContent", t: "area", rows: 10, req: true, v: "{\n  \"screens\": []\n}" }
      ],
      editWhen: ["draft"],
      actions: [
        { name: "GenerateAppDefinition", text: "generate", icon: "sap-icon://generate-shortcut", confirm: "confirmGenerate", when: ["draft"] },
        { name: "ValidateAppDefinition", text: "validate", icon: "sap-icon://validate" },
        { name: "PublishAppDefinition", text: "publish", icon: "sap-icon://upload-to-cloud", when: ["draft"] },
        { name: "ArchiveAppDefinition", text: "archive", confirm: "confirmArchive", when: ["draft", "published"] }
      ] },

    { key: "metadata", set: "MetadataObjects", group: "develop", icon: "sap-icon://tree", create: "newMetadata", order: "moduleName,type,position", name: "name",
      columns: [
        { f: "name", sub: "displayName", l: "colName" },
        { f: "type", l: "colType", t: "enum" },
        { f: "moduleName", l: "colModule", w: "Tablet" },
        ref("definitionId", { l: "colDefinition", t: "ref", set: "AppDefinitions", text: "name" }, { w: "Tablet" }),
        { f: "position", l: "colPosition", w: "Desktop" },
        CHANGED
      ],
      fields: [
        { f: "definitionId", l: "colDefinition", t: "ref", set: "AppDefinitions", text: "name", filter: "status eq 'draft'", req: true, createOnly: true, hint: "onlyDrafts" },
        { f: "type", l: "colType", t: "select", options: Object.keys(SAMPLES) },
        { f: "name", l: "colName", req: true },
        { f: "moduleName", l: "colModule", hint: "moduleHint" },
        { f: "displayName", l: "colDisplayName" },
        { f: "description", l: "colDescription" },
        { f: "position", l: "colPosition", t: "number", v: 0 },
        { f: "configuration", l: "colConfiguration", t: "area", rows: 10, samples: { by: "type", of: SAMPLES } }
      ] },

    { key: "dataTables", set: "DataTables", group: "develop", icon: "sap-icon://table-view", create: "newDataTable", order: "name", name: "name",
      columns: [
        { f: "name", sub: "description", l: "colName" },
        ref("applicationId", APP, { w: "Tablet" }),
        { f: "kind", l: "colKind", t: "enum", w: "Tablet" },
        { f: "recordCount", l: "colRecords" },
        { f: "revision", l: "colRevision", w: "Tablet" },
        { f: "isActive", l: "colActive", t: "bool", w: "Desktop" },
        { f: "refreshedAt", l: "colRefreshed", t: "date", w: "Desktop" }
      ],
      fields: [
        ref("applicationId", APP, { req: true, createOnly: true }),
        { f: "name", l: "colName", req: true },
        { f: "description", l: "colDescription" },
        { f: "kind", l: "colKind", t: "select", options: ["data", "complex"] },
        { f: "connectionId", l: "colConnection", t: "ref", set: "BackendConnections", text: "name" },
        { f: "keyField", l: "colKeyField", req: true, v: "code" },
        { f: "records", l: "colRecordsJson", t: "area", rows: 8, v: "[\n  { \"code\": \"1\", \"text\": \"High\" },\n  { \"code\": \"2\", \"text\": \"Low\" }\n]" },
        { f: "isActive", l: "colActive", t: "bool", v: true }
      ] },

    { key: "versions", set: "AppVersions", group: "develop", icon: "sap-icon://product", create: "newVersion", order: "versionNumber desc", name: "versionNumber",
      columns: [
        { f: "versionNumber", sub: "releaseNotes", l: "colVersion" },
        ref("mobileApplicationId", APP, { w: "Tablet" }),
        { f: "isMandatoryUpdate", l: "colMandatory", t: "bool", w: "Tablet" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "publishedAt", l: "colPublished", t: "date", w: "Desktop" }
      ],
      fields: [
        ref("mobileApplicationId", APP, { req: true, createOnly: true }),
        { f: "definitionId", l: "colDefinition", t: "ref", set: "AppDefinitions", text: "name", req: true, createOnly: true },
        { f: "versionNumber", l: "colVersion", req: true, hint: "1.0.0" },
        { f: "artifactUrl", l: "colArtifact" },
        { f: "checksum", l: "colChecksum" },
        { f: "releaseNotes", l: "colReleaseNotes", t: "area" },
        { f: "isMandatoryUpdate", l: "colMandatory", t: "bool" }
      ],
      actions: [
        { name: "PublishAppVersion", text: "publish", icon: "sap-icon://upload-to-cloud", when: ["pending", "deprecated"] },
        { name: "WithdrawAppVersion", text: "withdraw", confirm: "confirmWithdraw", when: ["pending", "published", "deprecated"] }
      ] },

    // ── operate ───────────────────────────────────────────────────────────
    { key: "devices", set: "Devices", group: "operate", icon: "sap-icon://iphone-2", create: "enrollDevice", order: "deviceName", name: "deviceName",
      columns: [
        { f: "deviceName", sub: "deviceModel", l: "colDevice" },
        ref("mobileApplicationId", APP, { w: "Desktop" }),
        { f: "platform", l: "colPlatform", t: "platform", w: "Tablet" },
        { f: "osVersion", l: "colOs", w: "Desktop" },
        { f: "appVersionInstalled", l: "colAppVersion", w: "Desktop" },
        { f: "groupName", l: "colGroup", w: "Desktop" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "lastSeenAt", l: "colLastSeen", t: "date", w: "Tablet" }
      ],
      fields: [
        ref("mobileApplicationId", APP, { req: true, createOnly: true }),
        { f: "deviceName", l: "colDevice", req: true },
        { f: "platform", l: "colPlatform", t: "select", options: PLATFORMS },
        { f: "osVersion", l: "colOs", req: true },
        { f: "deviceModel", l: "colModel" },
        { f: "manufacturer", l: "colManufacturer" },
        { f: "groupName", l: "colGroup" },
        { f: "userEmail", l: "colEmail", t: "email" },
        { f: "appVersionInstalled", l: "colAppVersion" },
        { f: "isManaged", l: "colManaged", t: "bool" }
      ],
      actions: [
        { name: "SetDeviceStatus", params: { status: "active" }, text: "activate", icon: "sap-icon://activate", when: ["enrolled", "suspended"] },
        { name: "SetDeviceStatus", params: { status: "suspended" }, text: "suspend", icon: "sap-icon://locked", when: ["enrolled", "active"] }
      ] },

    { key: "syncs", set: "SyncSessions", group: "operate", icon: "sap-icon://synchronize", create: "newSync", order: "createdAt desc", write: "Operate", noEdit: true,
      columns: [
        ref("deviceId", DEVICE),
        { f: "startedAt", l: "colStarted", t: "date" },
        { f: "direction", l: "colDirection", t: "enum", w: "Desktop" },
        { f: "recordsSent", f2: "recordsReceived", l: "colRecords", t: "sum", w: "Desktop" },
        { f: "bytesSent", f2: "bytesReceived", l: "colTransferred", t: "bytes", w: "Desktop" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "errorMessage", l: "colError", w: "Tablet" }
      ],
      fields: [
        ref("deviceId", DEVICE, { req: true }),
        ref("applicationId", APP, { req: true }),
        { f: "connectionId", l: "colConnection", t: "ref", set: "BackendConnections", text: "name", req: true },
        { f: "direction", l: "colDirection", t: "select", options: ["bidirectional", "download", "upload"] },
        { f: "clientAppVersion", l: "colClientVersion" }
      ],
      actions: [
        { name: "StartSyncSession", text: "start", icon: "sap-icon://media-play", when: ["pending"] },
        { name: "CompleteSyncSession", text: "complete", icon: "sap-icon://complete", when: ["inProgress"] },
        { name: "FailSyncSession", text: "markFailed", ask: { f: "errorMessage", l: "colError", req: true }, when: ["inProgress"] },
        { name: "CancelSyncSession", text: "cancelSync", when: ["pending", "inProgress"] }
      ] },

    { key: "transactions", set: "ClientTransactions", group: "operate", icon: "sap-icon://activity-items", create: "newTransaction", order: "createdAt desc", name: "transactionName",
      write: "Operate", editWhen: ["queued", "failed"],
      columns: [
        { f: "transactionName", sub: "objectType", l: "colTransaction" },
        ref("deviceId", DEVICE, { w: "Tablet" }),
        { f: "operation", l: "colOperation", t: "enum", w: "Desktop" },
        { f: "objectKey", l: "colObjectKey", w: "Tablet" },
        { f: "attempts", l: "colAttempts", w: "Desktop" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "errorMessage", l: "colError", w: "Tablet" },
        { f: "createdAt", l: "colCreated", t: "date", w: "Desktop" }
      ],
      fields: [
        ref("deviceId", DEVICE, { req: true, createOnly: true }),
        { f: "transactionName", l: "colTransaction", req: true },
        { f: "operation", l: "colOperation", t: "select", options: ["edit", "add", "delete"] },
        { f: "objectType", l: "colObjectType" },
        { f: "objectKey", l: "colObjectKey" },
        { f: "payload", l: "colPayload", t: "area", rows: 8, v: "{}" }
      ],
      actions: [
        { name: "ApplyTransaction", text: "apply", icon: "sap-icon://accept", when: ["queued"] },
        { name: "FailTransaction", text: "markFailed", ask: { f: "errorMessage", l: "colError", req: true }, when: ["queued"] },
        { name: "RetryTransaction", text: "retry", icon: "sap-icon://redo", when: ["failed"] },
        { name: "DiscardTransaction", text: "discard", confirm: "confirmDiscard", when: ["queued", "failed"] }
      ] },

    { key: "pushMessages", set: "PushMessages", group: "operate", icon: "sap-icon://ui-notifications", create: "newPushMessage", order: "createdAt desc", name: "title",
      write: "Operate", editWhen: ["draft", "failed"],
      columns: [
        { f: "title", sub: "body", l: "colTitle" },
        ref("applicationId", APP, { w: "Tablet" }),
        { f: "scope", l: "colScope", t: "enum", w: "Desktop" },
        { f: "delivered", f2: "recipients", l: "colDelivered", t: "of", w: "Tablet" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "sentAt", l: "colSent", t: "date", w: "Desktop" }
      ],
      fields: [
        ref("applicationId", APP, { req: true, createOnly: true }),
        { f: "title", l: "colTitle", req: true },
        { f: "body", l: "colBody", t: "area" },
        { f: "scope", l: "colScope", t: "select", options: SCOPES },
        { f: "targetGroupName", l: "colGroup", only: { f: "scope", v: "group" } },
        ref("targetDeviceId", DEVICE, { only: { f: "scope", v: "device" } })
      ],
      actions: [{ name: "SendPushMessage", text: "send", icon: "sap-icon://paper-plane", confirm: "confirmSend", when: ["draft", "failed"] }] },

    { key: "deployments", set: "Deployments", group: "operate", icon: "sap-icon://shipping-status", create: "newDeployment", order: "createdAt desc",
      editWhen: ["pending"],
      columns: [
        ref("appVersionId", { l: "colVersion", t: "ref", set: "AppVersions", text: "versionNumber" }),
        ref("mobileApplicationId", APP, { w: "Tablet" }),
        { f: "scope", l: "colScope", t: "enum", w: "Desktop" },
        { f: "devicesSucceeded", f2: "devicesTotal", l: "colProgress", t: "of", w: "Tablet" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "startedAt", l: "colStarted", t: "date", w: "Desktop" }
      ],
      fields: [
        { f: "appVersionId", l: "colVersion", t: "ref", set: "AppVersions", text: "versionNumber", req: true, createOnly: true },
        { f: "scope", l: "colScope", t: "select", options: SCOPES },
        { f: "targetGroupName", l: "colGroup", only: { f: "scope", v: "group" } },
        ref("targetDeviceId", DEVICE, { only: { f: "scope", v: "device" } }),
        { f: "notes", l: "colNotes", t: "area" }
      ],
      actions: [
        { name: "StartDeployment", text: "start", icon: "sap-icon://media-play", when: ["pending"] },
        { name: "CompleteDeployment", text: "complete", icon: "sap-icon://complete", when: ["deploying"],
          paramsOf: function (o) { return { devicesSucceeded: o.devicesTotal || 0, devicesFailed: 0 }; } },
        { name: "RollbackDeployment", text: "rollback", icon: "sap-icon://undo", confirm: "confirmRollback", when: ["deployed", "failed"] }
      ] },

    // ── connect ───────────────────────────────────────────────────────────
    { key: "connections", set: "BackendConnections", group: "connect", icon: "sap-icon://connected", create: "newConnection", order: "name", name: "name",
      columns: [
        { f: "name", sub: "backendUrl", l: "colName" },
        { f: "backendType", l: "colType", t: "enum", w: "Tablet" },
        { f: "authMethod", l: "colAuth", w: "Desktop" },
        { f: "sslEnabled", l: "colSsl", t: "bool", w: "Desktop" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "lastTestedAt", l: "colLastTest", t: "date", w: "Tablet" }
      ],
      fields: [
        { f: "name", l: "colName", req: true },
        { f: "backendUrl", l: "colUrl", req: true, v: "https://" },
        { f: "backendType", l: "colType", t: "select", options: ["s4hana", "ecc", "btp", "crm", "custom"] },
        { f: "authMethod", l: "colAuth", t: "select", options: ["oauth2", "basic", "saml", "certificate", "none"] },
        { f: "sysId", l: "colSysId" },
        { f: "client", l: "colClient" },
        { f: "language", l: "colLanguage", v: "EN" },
        { f: "destinationName", l: "colDestination" },
        { f: "description", l: "colDescription" },
        { f: "sslEnabled", l: "colSsl", t: "bool", v: true }
      ],
      actions: [{ name: "TestBackendConnection", text: "test", icon: "sap-icon://connected", scope: "Operate" }] },

    { key: "transmitConfigurations", set: "TransmitConfigurations", group: "connect", icon: "sap-icon://wrench", create: "newTransmit", order: "priority,name", name: "name",
      columns: [
        { f: "name", sub: "description", l: "colName" },
        ref("applicationId", APP, { w: "Tablet" }),
        { f: "connectType", l: "colConnectType", t: "enum" },
        { f: "priority", l: "colPriority", w: "Tablet" },
        { f: "pollingIntervalSeconds", l: "colPolling", w: "Desktop" },
        { f: "stayLoggedIn", l: "colStayLoggedIn", t: "bool", w: "Desktop" },
        { f: "isActive", l: "colActive", t: "bool", w: "Tablet" }
      ],
      fields: [
        ref("applicationId", APP, { req: true, createOnly: true }),
        { f: "name", l: "colName", req: true },
        { f: "description", l: "colDescription" },
        { f: "connectType", l: "colConnectType", t: "select", options: ["any", "wifi", "cellular", "ethernet", "vpn"] },
        { f: "priority", l: "colPriority", t: "number", v: 1 },
        { f: "pollingIntervalSeconds", l: "colPolling", t: "number", v: 0 },
        { f: "timeoutSeconds", l: "colTimeout", t: "number", v: 60 },
        { f: "retryCount", l: "colRetries", t: "number", v: 3 },
        { f: "stayLoggedIn", l: "colStayLoggedIn", t: "bool" },
        { f: "pushEnabled", l: "colPush", t: "bool" },
        { f: "backgroundSync", l: "colBackground", t: "bool" },
        { f: "compression", l: "colCompression", t: "bool", v: true },
        { f: "isActive", l: "colActive", t: "bool", v: true }
      ] },

    // ── administration ────────────────────────────────────────────────────
    { key: "users", set: "Users", group: "admin", icon: "sap-icon://employee", create: "newUser", order: "id", name: "displayName", read: "Admin", write: "Admin", localOnly: true,
      columns: [
        { f: "id", sub: "displayName", l: "colUser" },
        { f: "email", l: "colEmail", w: "Tablet" },
        { f: "roles", l: "colRoles", t: "list" },
        { f: "locked", l: "colAccess", t: "locked" },
        { f: "mustChangePassword", l: "colMustChange", t: "bool", w: "Desktop" },
        { f: "lastLoginAt", l: "colLastLogin", t: "date", w: "Tablet" }
      ],
      fields: [
        { f: "id", l: "colUser", req: true, createOnly: true, hint: "userHint" },
        { f: "displayName", l: "colDisplayName" },
        { f: "email", l: "colEmail", t: "email" },
        { f: "language", l: "colLanguage", t: "select", options: ["en", "de", "fr", "es", "ja", "tr"], labels: "language_" },
        { f: "roles", l: "colRoles", t: "multi", set: "Roles", text: "name", req: true, v: ["viewer"] },
        { f: "password", l: "initialPassword", t: "password", req: true, optionalOnEdit: true, hint: "passwordHint" },
        { f: "mustChangePassword", l: "colMustChange", t: "bool", v: true },
        { f: "locked", l: "colLocked", t: "bool" }
      ] },

    { key: "roles", set: "Roles", group: "admin", icon: "sap-icon://role", create: "newRole", order: "name", name: "name", read: "Admin", write: "Admin",
      locked: "builtIn", localOnly: true,
      columns: [
        { f: "name", sub: "description", l: "colName" },
        { f: "id", l: "colId", w: "Tablet" },
        { f: "scopes", l: "colScopes", t: "scopes" },
        { f: "builtIn", l: "colBuiltIn", t: "bool", w: "Tablet" }
      ],
      fields: [
        { f: "id", l: "colId", req: true, createOnly: true, hint: "idHint" },
        { f: "name", l: "colName", req: true },
        { f: "description", l: "colDescription" },
        { f: "scopes", l: "colScopes", t: "multi", options: ["Read", "Operate", "Manage", "Admin"], labels: "scope_", req: true, v: ["Read"] }
      ] },

    { key: "tenants", set: "Tenants", group: "admin", icon: "sap-icon://building", create: "newTenant", order: "name", name: "name", read: "Admin", write: "Admin",
      providerOnly: true, confirmDelete: "confirmOffboard",
      columns: [
        { f: "name", sub: "id", l: "colName" },
        { f: "plan", l: "colPlan", t: "enum" },
        { f: "contactEmail", l: "colEmail", w: "Desktop" },
        { f: "status", l: "colStatus", t: "status" },
        { f: "createdAt", l: "colCreated", t: "date", w: "Tablet" }
      ],
      fields: [
        { f: "id", l: "colId", req: true, createOnly: true, hint: "tenantIdHint" },
        { f: "name", l: "colName", req: true },
        { f: "contactEmail", l: "colEmail", t: "email" },
        { f: "plan", l: "colPlan", t: "select", options: ["free", "standard", "enterprise"], v: "standard" },
        { f: "status", l: "colStatus", t: "select", options: ["active", "suspended"] },
        { f: "maxApplications", l: "colMaxApps", t: "number", v: 0, hint: "limitHint" },
        { f: "maxDevices", l: "colMaxDevices", t: "number", v: 0, hint: "limitHint" },
        { f: "maxUsers", l: "colMaxUsers", t: "number", v: 0, hint: "limitHint" },
        { f: "adminUser", l: "firstAdmin", createOnly: true, localLogin: true, v: "admin" },
        { f: "adminPassword", l: "initialPassword", t: "password", createOnly: true, localLogin: true, req: true, hint: "passwordHint" }
      ] },

    { key: "audit", set: "AuditLog", group: "admin", icon: "sap-icon://history", order: "createdAt desc", name: "event", read: "Admin", write: "-",
      columns: [
        { f: "createdAt", l: "colTime", t: "date" },
        { f: "actor", l: "colUser" },
        { f: "event", l: "colEvent" },
        { f: "subject", l: "colSubject", w: "Tablet" },
        { f: "detail", l: "colDetail", w: "Desktop" },
        { f: "success", l: "colSuccess", t: "bool", w: "Tablet" }
      ],
      fields: [] }
  ];

  var mByKey = {};
  aResources.forEach(function (r) {
    r.read = r.read || "Read";
    r.write = r.write || "Manage";
    r.actions = r.actions || [];
    mByKey[r.key] = r;
  });

  return {
    all: aResources,
    byKey: function (sKey) { return Object.prototype.hasOwnProperty.call(mByKey, sKey) ? mByKey[sKey] : null; },

    /** May the user open the resource? */
    canRead: function (oResource, oSession) {
      return oSession.scopes.indexOf(oResource.read) >= 0 && (!oResource.providerOnly || oSession.isProvider)
        && (!oResource.localOnly || oSession.localLogin); // on SAP BTP, users and roles are maintained in the cockpit
    },

    canWrite: function (oResource, oSession) {
      return oSession.scopes.indexOf(oResource.write) >= 0;
    },

    canRun: function (oAction, oResource, oSession) {
      return oSession.scopes.indexOf(oAction.scope || oResource.write) >= 0;
    }
  };
});
