/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the console shows of every resource: navigation, columns, form fields
/// and lifecycle actions. The generic pages (list, object) render it. Labels
/// are text keys of views/i18n; the scopes come from the domain (accessTo,
/// scopeOfAction).
module uim.platform.agentry.presentation.web.catalog;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct UiColumn {
  string name;
  string label;
  string type = "text"; /// text, status, enum, bool, time, ref, texts, scopes, sum, of, bytes
  string sub; /// property shown as second line
  string second; /// second operand of sum / of / bytes
  string set; /// ref: entity set
  string display = "name"; /// ref: property shown
}

struct UiField {
  string name;
  string label;
  string type = "text"; /// text, area, bool, select, multi, ref, refs, number, password, email
  bool required;
  bool createOnly;
  string value; /// default of a new object
  string[] options; /// select, multi
  string prefix = "enum_"; /// text keys of the options
  string set; /// ref, refs
  string display = "name";
  string hint; /// text key or example
  string onlyField; /// shown only if this field …
  string onlyValue; /// … has this value
  bool optionalOnEdit;
  bool localLogin; /// only with the built-in login
}

struct UiAction {
  string name; /// OData action
  string label;
  string icon;
  string[] when; /// allowed statuses, empty = all
  string status; /// parameter of Set…Status
  string confirm; /// text key
  bool asksReason; /// needs an errorMessage
}

struct UiResource {
  string key; /// path segment, search type and notification target
  string set;
  string group;
  string icon;
  string create; /// text key of "New …", "" = cannot be created here
  string order;
  bool descending;
  string title = "name";
  UiColumn[] columns;
  UiField[] fields;
  UiAction[] actions;
  UiColumn[] facts; /// additional read-only properties of the object page
  string[] editWhen; /// statuses that allow changes, empty = all
  bool noEdit;
  bool localLogin; /// only with the built-in login (else maintained in SAP BTP)
  bool providerOnly;
  string locked; /// boolean property that forbids changes
  string confirmDelete = "confirmDelete";

  string readScope() const {
    return accessTo(set).read;
  }

  string writeScope() const {
    return accessTo(set).write;
  }

  string removeScope() const {
    return accessTo(set).remove;
  }
}

private UiColumn refColumn(string name, string label, string set, string display = "name") {
  return UiColumn(name, label, "ref", set: set, display: display);
}

private UiField refField(string name, string label, string set, string display = "name", bool required = true, bool createOnly = true) {
  return UiField(name, label, "ref", required, createOnly, set: set, display: display);
}

/// All resources in the order of the navigation.
const(UiResource)[] uiResources() {
  static const(UiResource)[] all;
  if (all.length == 0)
    all = buildResources();
  return all;
}

/// null if there is no such resource.
const(UiResource)* uiResource(string key) {
  auto found = uiResources.find!(r => r.key == key);
  return found.length ? &found[0] : null;
}

private UiResource[] buildResources() {
  auto platforms = enumValues!AppPlatform;
  auto scopes = enumValues!DeploymentScope;
  auto app = refField("applicationId", "colApplication", "MobileApplications");
  auto mobileApp = refField("mobileApplicationId", "colApplication", "MobileApplications");
  auto appColumn = refColumn("applicationId", "colApplication", "MobileApplications");
  auto mobileAppColumn = refColumn("mobileApplicationId", "colApplication", "MobileApplications");
  auto status = UiColumn("status", "colStatus", "status");
  auto targetGroup = UiField("targetGroupName", "colGroup", onlyField: "scope", onlyValue: "group");
  auto targetDevice = UiField("targetDeviceId", "colDevice", "ref", set: "Devices", display: "deviceName",
    onlyField: "scope", onlyValue: "device");

  return [
    // ── develop ─────────────────────────────────────────────────────────
    UiResource("apps", "MobileApplications", "develop", "device-mobile", "newApp", "name",
      columns: [
        UiColumn("name", "colName", sub: "packageName"), UiColumn("platform", "colPlatform", "enum"),
        UiColumn("vendor", "colVendor"), status, UiColumn("updatedAt", "colChanged", "time")
      ],
      fields: [
        UiField("name", "colName", required: true),
        UiField("packageName", "colPackage", required: true, hint: "com.example.app"),
        UiField("platform", "colPlatform", "select", options: platforms),
        UiField("vendor", "colVendor"), UiField("category", "colCategory"),
        UiField("contactEmail", "colEmail", "email"), UiField("minOsVersion", "colMinOs"),
        UiField("description", "colDescription", "area"),
        UiField("offlineCapable", "colOffline", "bool", value: "true"),
        UiField("pushNotificationsEnabled", "colPush", "bool")
      ],
      actions: [
        UiAction("SetMobileApplicationStatus", "activate", "check", ["draft", "deprecated"], "active"),
        UiAction("SetMobileApplicationStatus", "deprecate", "alert-triangle", ["active"], "deprecated"),
        UiAction("SetMobileApplicationStatus", "archive", "archive", ["draft", "active", "deprecated"], "archived", "confirmArchive")
      ]),
    UiResource("definitions", "AppDefinitions", "develop", "file-text", "newDefinition", "name",
      columns: [
        UiColumn("name", "colName", sub: "description"), appColumn, UiColumn("schemaVersion", "colSchema"),
        UiColumn("validationPassed", "colValid", "bool"), status, UiColumn("publishedAt", "colPublished", "time")
      ],
      fields: [
        app, UiField("name", "colName", required: true), UiField("description", "colDescription", "area"),
        UiField("definitionFormat", "colFormat", "select", options: ["json", "xml"]),
        UiField("schemaVersion", "colSchema", value: "1.0"), UiField("targetPlatform", "colPlatform"),
        UiField("businessObjectModel", "colBom"),
        UiField("definitionContent", "colContent", "code", required: true, value: "{\n  \"screens\": []\n}")
      ],
      actions: [
        UiAction("GenerateAppDefinition", "generate", "refresh", ["draft"], confirm: "confirmGenerate"),
        UiAction("ValidateAppDefinition", "validate", "check"),
        UiAction("PublishAppDefinition", "publish", "upload", ["draft"]),
        UiAction("ArchiveAppDefinition", "archive", "archive", ["draft", "published"], confirm: "confirmArchive")
      ],
      facts: [UiColumn("validationErrors", "colError")], editWhen: ["draft"]),
    UiResource("metadata", "MetadataObjects", "develop", "hierarchy-2", "newMetadata", "name",
      columns: [
        UiColumn("name", "colName", sub: "displayName"), UiColumn("type", "colType", "enum"),
        UiColumn("moduleName", "colModule"), refColumn("definitionId", "colDefinition", "AppDefinitions"),
        UiColumn("position", "colPosition"), UiColumn("updatedAt", "colChanged", "time")
      ],
      fields: [
        refField("definitionId", "colDefinition", "AppDefinitions"),
        UiField("type", "colType", "select", options: enumValues!MetadataType),
        UiField("name", "colName", required: true), UiField("moduleName", "colModule", hint: "moduleHint"),
        UiField("displayName", "colDisplayName"), UiField("description", "colDescription", "area"),
        UiField("position", "colPosition", "number", value: "0"),
        UiField("configuration", "colConfiguration", "code", value: "{}")
      ]),
    UiResource("dataTables", "DataTables", "develop", "table", "newDataTable", "name",
      columns: [
        UiColumn("name", "colName", sub: "description"), appColumn, UiColumn("kind", "colKind", "enum"),
        UiColumn("recordCount", "colRecords"), UiColumn("revision", "colRevision"), UiColumn("isActive", "colActive", "bool"),
        UiColumn("refreshedAt", "colRefreshed", "time")
      ],
      fields: [
        app, UiField("name", "colName", required: true), UiField("description", "colDescription"),
        UiField("kind", "colKind", "select", options: enumValues!DataTableKind),
        refField("connectionId", "colConnection", "BackendConnections", "name", false, false),
        UiField("keyField", "colKeyField", required: true, value: "code"),
        UiField("records", "colRecordsJson", "code", value: "[\n  { \"code\": \"1\", \"text\": \"High\" }\n]"),
        UiField("isActive", "colActive", "bool", value: "true")
      ]),
    UiResource("versions", "AppVersions", "develop", "package", "newVersion", "createdAt", true, "versionNumber",
      columns: [
        UiColumn("versionNumber", "colVersion", sub: "releaseNotes"), mobileAppColumn,
        UiColumn("isMandatoryUpdate", "colMandatory", "bool"), status, UiColumn("publishedAt", "colPublished", "time")
      ],
      fields: [
        mobileApp, refField("definitionId", "colDefinition", "AppDefinitions"),
        UiField("versionNumber", "colVersion", required: true, hint: "1.0.0"), UiField("artifactUrl", "colArtifact"),
        UiField("checksum", "colChecksum"), UiField("releaseNotes", "colReleaseNotes", "area"),
        UiField("isMandatoryUpdate", "colMandatory", "bool")
      ],
      actions: [
        UiAction("PublishAppVersion", "publish", "upload", ["pending", "deprecated"]),
        UiAction("WithdrawAppVersion", "withdraw", "x", ["pending", "published", "deprecated"], confirm: "confirmWithdraw")
      ]),

    // ── operate ─────────────────────────────────────────────────────────
    UiResource("devices", "Devices", "operate", "devices", "enrollDevice", "deviceName", false, "deviceName",
      columns: [
        UiColumn("deviceName", "colDevice", sub: "deviceModel"), mobileAppColumn, UiColumn("platform", "colPlatform", "enum"),
        UiColumn("osVersion", "colOs"), UiColumn("appVersionInstalled", "colAppVersion"), UiColumn("groupName", "colGroup"), status,
        UiColumn("lastSeenAt", "colLastSeen", "time")
      ],
      fields: [
        mobileApp, UiField("deviceName", "colDevice", required: true),
        UiField("platform", "colPlatform", "select", options: platforms), UiField("osVersion", "colOs", required: true),
        UiField("deviceModel", "colModel"), UiField("manufacturer", "colManufacturer"), UiField("groupName", "colGroup"),
        UiField("userEmail", "colEmail", "email"), UiField("appVersionInstalled", "colAppVersion"),
        UiField("isManaged", "colManaged", "bool")
      ],
      actions: [
        UiAction("SetDeviceStatus", "activate", "check", ["enrolled", "suspended"], "active"),
        UiAction("SetDeviceStatus", "suspend", "lock", ["enrolled", "active"], "suspended")
      ]),
    UiResource("syncs", "SyncSessions", "operate", "refresh", "newSync", "createdAt", true, "id",
      columns: [
        refColumn("deviceId", "colDevice", "Devices", "deviceName"), UiColumn("startedAt", "colStarted", "time"),
        UiColumn("direction", "colDirection", "enum"), UiColumn("recordsSent", "colRecords", "sum", second: "recordsReceived"),
        UiColumn("bytesSent", "colTransferred", "bytes", second: "bytesReceived"), status, UiColumn("errorMessage", "colError")
      ],
      fields: [
        refField("deviceId", "colDevice", "Devices", "deviceName"), app,
        refField("connectionId", "colConnection", "BackendConnections"),
        UiField("direction", "colDirection", "select", options: ["bidirectional", "download", "upload"]),
        UiField("clientAppVersion", "colClientVersion")
      ],
      actions: [
        UiAction("StartSyncSession", "start", "player-play", ["pending"]),
        UiAction("CompleteSyncSession", "complete", "check", ["inProgress"]),
        UiAction("FailSyncSession", "markFailed", "alert-triangle", ["inProgress"], asksReason: true),
        UiAction("CancelSyncSession", "cancelSync", "x", ["pending", "inProgress"])
      ], noEdit: true),
    UiResource("transactions", "ClientTransactions", "operate", "arrows-exchange", "newTransaction", "createdAt", true, "transactionName",
      columns: [
        UiColumn("transactionName", "colTransaction", sub: "objectType"), refColumn("deviceId", "colDevice", "Devices", "deviceName"),
        UiColumn("operation", "colOperation", "enum"), UiColumn("objectKey", "colObjectKey"), UiColumn("attempts", "colAttempts"),
        status, UiColumn("errorMessage", "colError")
      ],
      fields: [
        refField("deviceId", "colDevice", "Devices", "deviceName"), UiField("transactionName", "colTransaction", required: true),
        UiField("operation", "colOperation", "select", options: ["edit", "add", "delete"]),
        UiField("objectType", "colObjectType"), UiField("objectKey", "colObjectKey"),
        UiField("payload", "colPayload", "code", value: "{}")
      ],
      actions: [
        UiAction("ApplyTransaction", "apply", "check", ["queued"]),
        UiAction("FailTransaction", "markFailed", "alert-triangle", ["queued"], asksReason: true),
        UiAction("RetryTransaction", "retry", "refresh", ["failed"]),
        UiAction("DiscardTransaction", "discard", "trash", ["queued", "failed"], confirm: "confirmDiscard")
      ], editWhen: ["queued", "failed"]),
    UiResource("pushMessages", "PushMessages", "operate", "bell", "newPushMessage", "createdAt", true, "title",
      columns: [
        UiColumn("title", "colTitle", sub: "body"), appColumn, UiColumn("scope", "colScope", "enum"),
        UiColumn("delivered", "colDelivered", "of", second: "recipients"), status, UiColumn("sentAt", "colSent", "time")
      ],
      fields: [
        app, UiField("title", "colTitle", required: true), UiField("body", "colBody", "area"),
        UiField("scope", "colScope", "select", options: scopes), targetGroup, targetDevice
      ],
      actions: [UiAction("SendPushMessage", "send", "send", ["draft", "failed"], confirm: "confirmSend")],
      editWhen: ["draft", "failed"]),
    UiResource("deployments", "Deployments", "operate", "rocket", "newDeployment", "createdAt", true, "id",
      columns: [
        refColumn("appVersionId", "colVersion", "AppVersions", "versionNumber"), mobileAppColumn,
        UiColumn("scope", "colScope", "enum"), UiColumn("devicesSucceeded", "colProgress", "of", second: "devicesTotal"), status,
        UiColumn("startedAt", "colStarted", "time")
      ],
      fields: [
        refField("appVersionId", "colVersion", "AppVersions", "versionNumber"),
        UiField("scope", "colScope", "select", options: scopes), targetGroup, targetDevice, UiField("notes", "colNotes", "area")
      ],
      actions: [
        UiAction("StartDeployment", "start", "player-play", ["pending"]),
        UiAction("CompleteDeployment", "complete", "check", ["deploying"]),
        UiAction("RollbackDeployment", "rollback", "arrow-back-up", ["deployed", "failed"], confirm: "confirmRollback")
      ], editWhen: ["pending"]),
    // created by an upload on the page of the file storage
    UiResource("files", "Files", "operate", "folder", "", "name",
      columns: [
        UiColumn("name", "colName", sub: "description"), UiColumn("folder", "c_folder"), appColumn,
        UiColumn("sizeBytes", "c_size", "bytes"), UiColumn("mimeType", "colType"), UiColumn("sha256", "c_sha256")
      ],
      fields: [
        UiField("name", "colName", required: true), UiField("folder", "c_folder", hint: "c_folderHint"),
        refField("applicationId", "colApplication", "MobileApplications", "name", false, false),
        UiField("description", "colDescription", "area")
      ]),

    // ── connect ─────────────────────────────────────────────────────────
    UiResource("connections", "BackendConnections", "connect", "plug-connected", "newConnection", "name",
      columns: [
        UiColumn("name", "colName", sub: "backendUrl"), UiColumn("backendType", "colType", "enum"),
        UiColumn("authMethod", "colAuth", "enum"), UiColumn("sslEnabled", "colSsl", "bool"), status,
        UiColumn("lastTestedAt", "colLastTest", "time")
      ],
      fields: [
        UiField("name", "colName", required: true), UiField("backendUrl", "colUrl", required: true, value: "https://"),
        UiField("backendType", "colType", "select", options: ["s4hana", "ecc", "btp", "crm", "custom"]),
        UiField("authMethod", "colAuth", "select", options: ["oauth2", "basic", "saml", "certificate", "none"]),
        UiField("sysId", "colSysId"), UiField("client", "colClient"), UiField("language", "colLanguage", value: "EN"),
        UiField("destinationName", "colDestination"), UiField("description", "colDescription", "area"),
        UiField("sslEnabled", "colSsl", "bool", value: "true")
      ],
      actions: [UiAction("TestBackendConnection", "test", "plug-connected")]),
    UiResource("transmitConfigurations", "TransmitConfigurations", "connect", "adjustments", "newTransmit", "name",
      columns: [
        UiColumn("name", "colName", sub: "description"), appColumn, UiColumn("connectType", "colConnectType", "enum"),
        UiColumn("priority", "colPriority"), UiColumn("pollingIntervalSeconds", "colPolling"), UiColumn("isActive", "colActive", "bool")
      ],
      fields: [
        app, UiField("name", "colName", required: true), UiField("description", "colDescription"),
        UiField("connectType", "colConnectType", "select", options: enumValues!ConnectType),
        UiField("priority", "colPriority", "number", value: "1"),
        UiField("pollingIntervalSeconds", "colPolling", "number", value: "0"),
        UiField("timeoutSeconds", "colTimeout", "number", value: "60"), UiField("retryCount", "colRetries", "number", value: "3"),
        UiField("stayLoggedIn", "colStayLoggedIn", "bool"), UiField("pushEnabled", "colPush", "bool"),
        UiField("backgroundSync", "colBackground", "bool"), UiField("compression", "colCompression", "bool", value: "true"),
        UiField("isActive", "colActive", "bool", value: "true")
      ]),

    // ── administration ──────────────────────────────────────────────────
    UiResource("users", "Users", "admin", "users", "newUser", "id", false, "displayName",
      columns: [
        UiColumn("id", "colUser", sub: "displayName"), UiColumn("email", "colEmail"), UiColumn("roles", "colRoles", "texts"),
        UiColumn("locked", "colLocked", "bool"), UiColumn("lastLoginAt", "colLastLogin", "time")
      ],
      fields: [
        UiField("id", "colUser", required: true, createOnly: true, hint: "userHint"), UiField("displayName", "colDisplayName"),
        UiField("email", "colEmail", "email"),
        UiField("language", "colLanguage", "select", options: supportedLanguages, prefix: "language_"),
        UiField("roles", "colRoles", "refs", required: true, value: "viewer", set: "Roles"),
        UiField("password", "initialPassword", "password", required: true, hint: "passwordHint", optionalOnEdit: true),
        UiField("mustChangePassword", "colMustChange", "bool", value: "true"), UiField("locked", "colLocked", "bool")
      ], localLogin: true),
    UiResource("roles", "Roles", "admin", "id-badge-2", "newRole", "name",
      columns: [
        UiColumn("name", "colName", sub: "description"), UiColumn("id", "colId"), UiColumn("scopes", "colScopes", "scopes"),
        UiColumn("builtIn", "colBuiltIn", "bool")
      ],
      fields: [
        UiField("id", "colId", required: true, createOnly: true, hint: "idHint"), UiField("name", "colName", required: true),
        UiField("description", "colDescription", "area"),
        UiField("scopes", "colScopes", "multi", required: true, value: "Read", options: knownScopes, prefix: "scope_")
      ], localLogin: true, locked: "builtIn"),
    UiResource("tenants", "Tenants", "admin", "building", "newTenant", "name",
      columns: [
        UiColumn("name", "colName", sub: "id"), UiColumn("plan", "colPlan", "enum"), UiColumn("contactEmail", "colEmail"), status,
        UiColumn("createdAt", "colCreated", "time")
      ],
      fields: [
        UiField("id", "colId", required: true, createOnly: true, hint: "tenantIdHint"), UiField("name", "colName", required: true),
        UiField("contactEmail", "colEmail", "email"),
        UiField("plan", "colPlan", "select", value: "standard", options: enumValues!TenantPlan),
        UiField("status", "colStatus", "select", options: enumValues!TenantStatus),
        UiField("maxApplications", "colMaxApps", "number", value: "0", hint: "limitHint"),
        UiField("maxDevices", "colMaxDevices", "number", value: "0", hint: "limitHint"),
        UiField("maxUsers", "colMaxUsers", "number", value: "0", hint: "limitHint"),
        UiField("adminUser", "firstAdmin", required: true, createOnly: true, value: "admin", localLogin: true),
        UiField("adminPassword", "initialPassword", "password", required: true, createOnly: true, hint: "passwordHint", localLogin: true)
      ], providerOnly: true, confirmDelete: "confirmOffboard"),
    UiResource("audit", "AuditLog", "admin", "history", "", "createdAt", true, "event",
      columns: [
        UiColumn("createdAt", "colTime", "time"), UiColumn("actor", "colUser"), UiColumn("event", "colEvent", sub: "detail"),
        UiColumn("subject", "colSubject"), UiColumn("success", "colSuccess", "bool")
      ], noEdit: true),
  ];
}

///
unittest {
  mixin(ShowTest!("console catalog"));

  auto model = agentryODataModel();
  void known(string key) {
    foreach (language; supportedLanguages)
      assert(hasWebText(language, key), language ~ ": " ~ key);
  }

  foreach (r; uiResources) {
    assert(model.has(r.set), r.set);
    auto set = model.find(r.set);
    foreach (key; ["nav_" ~ r.key, "one_" ~ r.key, "group_" ~ r.group, r.confirmDelete])
      known(key);
    if (r.create.length)
      known(r.create);
    assert(set.hasProperty(r.title) && set.hasProperty(r.order), r.key);
    foreach (c; r.columns ~ r.facts) {
      known(c.label);
      assert(set.hasProperty(c.name), r.key ~ "." ~ c.name);
      assert(c.sub.length == 0 || set.hasProperty(c.sub), r.key ~ "." ~ c.sub);
      assert(c.second.length == 0 || set.hasProperty(c.second), r.key ~ "." ~ c.second);
      assert(c.type != "ref" || model.find(c.set).hasProperty(c.display), r.key ~ "." ~ c.name);
    }
    foreach (f; r.fields) {
      known(f.label);
      assert(set.hasProperty(f.name) || f.type == "password" || r.key == "tenants", r.key ~ "." ~ f.name);
      foreach (o; f.options)
        known(f.prefix ~ o);
    }
    foreach (a; r.actions) {
      known(a.label);
      assert(model.hasAction(a.name) && model.findAction(a.name).returnEntitySet == r.set, a.name);
      if (a.confirm.length)
        known(a.confirm);
    }
  }
  // every status is translated
  foreach (s; enumValues!AppStatus ~ enumValues!AppVersionStatus ~ enumValues!DefinitionStatus ~ enumValues!DeviceStatus
      ~ enumValues!SyncStatus ~ enumValues!ConnectionStatus ~ enumValues!DeploymentStatus ~ enumValues!TransactionStatus
      ~ enumValues!PushStatus ~ enumValues!TenantStatus)
    known("enum_" ~ s);
  assert(uiResource("files").removeScope == manageScope && uiResource("nothing") is null);
}
