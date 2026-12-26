/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the console shows of every resource: navigation, columns, form
/// fields, actions and related objects. The generic pages (list, object)
/// render it. Labels are text keys of views/i18n.
module uim.platform.service_manager.presentation.web.catalog;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

struct UiColumn {
  string name;
  string label;
  string type = "text"; /// text, status, enum, bool, time, link, resource, texts, scopes, of, bytes, secret
  string sub; /// property shown as second line
  string second; /// link: property with the id; of: property with the limit; resource: property with the type
  string target; /// link: key of the resource
  string prefix = "enum_"; /// enum: text keys of the values
}

struct UiField {
  string name;
  string label;
  string type = "text"; /// text, area, code, bool, select, multi, ref, refs, number, password, email
  bool required;
  bool createOnly;
  string value; /// default of a new object
  string[] options; /// select, multi
  string prefix = "enum_"; /// text keys of the options
  string source; /// ref, refs: key of the resource
  string sourceGroup; /// ref: property shown before the name of an option
  string sameAs; /// ref: while editing only options with the same value of this property
  string hint; /// text key or example
  bool optionalOnEdit;
}

struct UiAction {
  string name; /// OData action
  string label;
  string icon;
  string parameter; /// name of the parameter with the id
  string[] when; /// allowed statuses, empty = all
  string[] onlyIf; /// one of these boolean properties is set
  string succeeded; /// "true" / "false": parameter succeeded
  string confirm; /// text key
  bool asksReason; /// needs an errorMessage
}

/// Objects that refer to the shown one.
struct UiRelated {
  string key; /// resource
  string property; /// its property with the id of the shown object
  bool create; /// offer to create one
}

struct UiResource {
  string key; /// path segment
  string set; /// entity set
  string type; /// type of search hits and notification targets
  string group;
  string icon;
  string create; /// text key of "New …", "" = cannot be created here
  string readScope;
  string writeScope;
  string order = "name";
  bool descending;
  string title = "name";
  string filter; /// property of the filter above the list
  string filterLabel = "colStatus";
  string[] filterValues;
  string resourceType; /// labels and operations refer to it as …
  UiColumn[] columns;
  UiField[] fields;
  UiAction[] actions;
  UiColumn[] facts; /// additional read-only properties of the object page
  UiRelated[] related;
  bool noEdit;
  bool noDelete;
  bool localLogin; /// maintained in SAP BTP in xsuaa mode
  bool providerOnly;
  string locked; /// boolean property that forbids the deletion
  string remove = "delete"; /// text key
  string confirmDelete = "confirmDelete";
}

/// All resources in the order of the navigation.
const(UiResource)[] uiResources() {
  static const(UiResource)[] all; // built once per thread
  if (all.length == 0)
    all = buildResources();
  return all;
}

/// null if there is no such resource.
const(UiResource)* uiResource(string key) {
  auto found = uiResources.find!(r => r.key == key);
  return found.length ? &found[0] : null;
}

/// By the type of a search hit or notification ("instance").
const(UiResource)* uiResourceOfType(string type) {
  auto found = uiResources.find!(r => r.type == type);
  return found.length ? &found[0] : null;
}

private UiColumn link(string name, string label, string id, string target) {
  return UiColumn(name, label, "link", second: id, target: target);
}

private UiResource[] buildResources() {
  auto status = UiColumn("status", "colStatus", "status");
  auto created = UiColumn("createdAt", "colCreated", "time");
  auto changed = UiColumn("updatedAt", "colChanged", "time");
  auto name = UiField("name", "colName", required: true);
  auto description = UiField("description", "colDescription", "area");
  auto resourceTypes = domainEnumValues!ResourceType;

  return [
    // ── services ────────────────────────────────────────────────────────
    UiResource("instances", "ServiceInstances", "instance", "services", "package", "newInstance", readScope, writeScope,
      filter: "status", filterValues: domainEnumValues!ServiceInstanceStatus, resourceType: "serviceInstance",
      columns: [
        UiColumn("name", "colName"), link("offeringName", "one_offerings", "offeringId", "offerings"),
        link("planName", "one_plans", "planId", "plans"), link("platformName", "one_platforms", "platformId", "platforms"),
        UiColumn("bindingCount", "nav_bindings"), status, changed
      ],
      fields: [
        name,
        UiField("planId", "one_plans", "ref", true, source: "plans", sourceGroup: "offeringName", sameAs: "offeringId"),
        UiField("platformId", "one_platforms", "ref", createOnly: true, source: "platforms"),
        UiField("parameters", "colParameters", "code", hint: "jsonHint"), UiField("context", "colContext", "code", hint: "jsonHint"),
        UiField("shared", "colShared", "bool"), UiField("usable", "colUsable", "bool", value: "true")
      ],
      facts: [UiColumn("dashboardUrl", "colDashboard")],
      related: [
        UiRelated("bindings", "instanceId", true), UiRelated("files", "instanceId", true),
        UiRelated("labels", "resourceId", true), UiRelated("operations", "resourceId")
      ], remove: "deprovision", confirmDelete: "confirmDeprovision"),
    UiResource("bindings", "ServiceBindings", "binding", "services", "key", "newBinding", readScope, writeScope,
      filter: "status", filterValues: domainEnumValues!ServiceBindingStatus, resourceType: "serviceBinding",
      columns: [
        UiColumn("name", "colName"), link("instanceName", "one_instances", "instanceId", "instances"), status, created
      ],
      fields: [
        UiField("name", "colName", required: true, createOnly: true),
        UiField("instanceId", "one_instances", "ref", true, true, source: "instances"),
        UiField("parameters", "colParameters", "code", createOnly: true, hint: "jsonHint"),
        UiField("bindResource", "colBindResource", "code", createOnly: true, hint: "jsonHint")
      ],
      facts: [UiColumn("credentials", "colCredentials", "secret")],
      related: [UiRelated("labels", "resourceId", true), UiRelated("operations", "resourceId")], noEdit: true),
    UiResource("operations", "Operations", "operation", "services", "arrows-exchange", "", readScope, adminScope,
      order: "createdAt", descending: true, title: "description", filter: "status",
      filterValues: domainEnumValues!OperationStatus,
      columns: [
        UiColumn("startedAt", "colStarted", "time"), UiColumn("type", "colType", "enum", prefix: "op_"),
        UiColumn("resourceId", "colResource", "resource", second: "resourceType"), UiColumn("description", "colDescription"),
        status, UiColumn("completedAt", "colCompleted", "time")
      ],
      facts: [UiColumn("errorMessage", "colError")],
      actions: [
        UiAction("CompleteOperation", "complete", "check", "operationId", ["pending", "inProgress"], succeeded: "true"),
        UiAction("CompleteOperation", "markFailed", "x", "operationId", ["pending", "inProgress"], succeeded: "false", asksReason: true)
      ], noEdit: true),
    UiResource("labels", "Labels", "label", "services", "file-text", "newLabel", readScope, writeScope, order: "key", title: "key",
      filter: "resourceType", filterLabel: "colType", filterValues: resourceTypes,
      columns: [
        UiColumn("key", "colKey"), UiColumn("value", "colValue"),
        UiColumn("resourceId", "colResource", "resource", second: "resourceType"), changed
      ],
      fields: [
        UiField("resourceType", "colType", "select", true, true, options: resourceTypes),
        UiField("resourceId", "colResourceId", required: true, createOnly: true),
        UiField("key", "colKey", required: true, createOnly: true, hint: "environment"), UiField("value", "colValue")
      ]),
    UiResource("files", "Files", "file", "services", "folders", "", readScope, writeScope,
      columns: [
        UiColumn("name", "colName", sub: "folder"), link("instanceName", "one_instances", "instanceId", "instances"),
        UiColumn("sizeBytes", "c_size", "bytes"), created
      ],
      fields: [
        name, UiField("folder", "c_folder", hint: "c_folderHint"),
        UiField("instanceId", "one_instances", "ref", source: "instances"), description
      ],
      facts: [UiColumn("mimeType", "colType"), UiColumn("sha256", "c_sha256")]),

    // ── catalog ─────────────────────────────────────────────────────────
    UiResource("offerings", "ServiceOfferings", "offering", "catalog", "hierarchy-2", "newOffering", readScope, adminScope,
      filter: "status", filterValues: domainEnumValues!ServiceOfferingStatus, resourceType: "serviceOffering",
      columns: [
        UiColumn("name", "colName", sub: "description"), UiColumn("category", "colCategory", "enum"),
        UiColumn("bindable", "colBindable", "bool"), UiColumn("planCount", "nav_plans"), status
      ],
      fields: [
        UiField("brokerId", "one_brokers", "ref", true, true, source: "brokers"), name, description,
        UiField("category", "colCategory", "select", options: domainEnumValues!ServiceCategory, value: "other"),
        UiField("status", "colStatus", "select", options: domainEnumValues!ServiceOfferingStatus, value: "available"),
        UiField("bindable", "colBindable", "bool", value: "true"),
        UiField("planUpdateable", "colPlanUpdateable", "bool", value: "true")
      ],
      facts: [UiColumn("tags", "colTags", "texts"), UiColumn("catalogId", "colCatalogId")],
      related: [UiRelated("plans", "offeringId", true), UiRelated("labels", "resourceId", true)]),
    UiResource("plans", "ServicePlans", "plan", "catalog", "adjustments", "newPlan", readScope, adminScope,
      filter: "pricing", filterLabel: "colPricing", filterValues: domainEnumValues!ServicePlanPricing, resourceType: "servicePlan",
      columns: [
        UiColumn("name", "colName", sub: "description"), link("offeringName", "one_offerings", "offeringId", "offerings"),
        UiColumn("pricing", "colPricing", "enum"), UiColumn("instanceCount", "nav_instances", "of", second: "maxInstances")
      ],
      fields: [
        UiField("offeringId", "one_offerings", "ref", true, true, source: "offerings"), name, description,
        UiField("pricing", "colPricing", "select", options: domainEnumValues!ServicePlanPricing, value: "free"),
        UiField("maxInstances", "colMaxInstances", "number", value: "0", hint: "unlimitedHint"),
        UiField("bindable", "colBindable", "bool", value: "true"),
        UiField("planUpdateable", "colPlanUpdateable", "bool", value: "true"),
        UiField("schemas", "colSchemas", "code", hint: "jsonHint")
      ],
      facts: [UiColumn("catalogId", "colCatalogId")],
      related: [UiRelated("instances", "planId", true), UiRelated("labels", "resourceId", true)]),
    UiResource("brokers", "ServiceBrokers", "broker", "catalog", "plug-connected", "newBroker", readScope, adminScope,
      filter: "status", filterValues: domainEnumValues!ServiceBrokerStatus, resourceType: "serviceBroker",
      columns: [
        UiColumn("name", "colName", sub: "brokerUrl"), UiColumn("offeringCount", "nav_offerings"),
        UiColumn("lastCatalogFetch", "colLastFetch", "time"), status
      ],
      fields: [
        name, UiField("brokerUrl", "colBrokerUrl", required: true, hint: "https://broker.example.com"),
        UiField("credentials", "colCredentials", "password", hint: "brokerCredentialsHint"),
        UiField("status", "colStatus", "select", options: domainEnumValues!ServiceBrokerStatus, value: "active"), description
      ],
      actions: [UiAction("SyncBrokerCatalog", "syncCatalog", "refresh", "brokerId")],
      facts: [UiColumn("catalogError", "colCatalogError"), UiColumn("hasCredentials", "colHasCredentials", "bool")],
      related: [UiRelated("offerings", "brokerId"), UiRelated("labels", "resourceId", true)]),
    UiResource("platforms", "Platforms", "platform", "catalog", "devices", "newPlatform", readScope, adminScope,
      filter: "status", filterValues: domainEnumValues!PlatformStatus, resourceType: "platform",
      columns: [
        UiColumn("name", "colName", sub: "description"), UiColumn("type", "colType", "enum"), UiColumn("region", "colRegion"),
        UiColumn("instanceCount", "nav_instances"), status
      ],
      fields: [
        name, UiField("type", "colType", "select", options: domainEnumValues!PlatformType, value: "cloudFoundry"),
        UiField("status", "colStatus", "select", options: domainEnumValues!PlatformStatus, value: "active"),
        UiField("region", "colRegion", hint: "eu10"), UiField("subaccountId", "colSubaccount"),
        UiField("brokerUrl", "colBrokerUrl"), UiField("credentials", "colCredentials", "password", hint: "secretKeep"), description
      ],
      facts: [UiColumn("hasCredentials", "colHasCredentials", "bool")],
      related: [UiRelated("instances", "platformId", true), UiRelated("labels", "resourceId", true)]),

    // ── administration ──────────────────────────────────────────────────
    UiResource("users", "Users", "user", "admin", "users", "newUser", adminScope, adminScope, order: "id", title: "displayName",
      columns: [
        UiColumn("displayName", "colDisplayName", sub: "id"), UiColumn("email", "colEmail"), UiColumn("roles", "colRoles", "texts"),
        UiColumn("locked", "colLocked", "bool"), UiColumn("lastLoginAt", "colLastLogin", "time")
      ],
      fields: [
        UiField("id", "colUser", required: true, createOnly: true, hint: "idHint"), UiField("displayName", "colDisplayName"),
        UiField("email", "colEmail", "email"),
        UiField("language", "colLanguage", "select", options: supportedLanguages, prefix: "language_", value: fallbackLanguage),
        UiField("password", "password", "password", true, hint: "passwordKeep", optionalOnEdit: true),
        UiField("roles", "colRoles", "refs", true, source: "roles", value: defaultUserRole), UiField("locked", "colLocked", "bool")
      ],
      actions: [UiAction("UnlockUser", "unlock", "key", "id", onlyIf: ["locked", "temporarilyLocked"])],
      facts: [UiColumn("temporarilyLocked", "colTemporarilyLocked", "bool"), UiColumn("failedLogins", "colFailedLogins")],
      localLogin: true),
    UiResource("roles", "Roles", "role", "admin", "id-badge-2", "newRole", adminScope, adminScope, order: "createdAt",
      columns: [
        UiColumn("name", "colName", sub: "description"), UiColumn("scopes", "colScopes", "scopes"),
        UiColumn("builtIn", "colBuiltIn", "bool"), UiColumn("userCount", "nav_users")
      ],
      fields: [
        UiField("id", "colId", required: true, createOnly: true, hint: "idHint"), name,
        UiField("scopes", "colScopes", "multi", true, options: knownScopes, prefix: "scope_", value: readScope), description
      ], localLogin: true, locked: "builtIn"),
    UiResource("tenants", "Tenants", "tenant", "admin", "building", "newTenant", adminScope, adminScope, order: "id",
      filter: "status", filterValues: domainEnumValues!TenantStatus,
      columns: [
        UiColumn("name", "colName", sub: "id"), UiColumn("plan", "colPlan", "enum"),
        UiColumn("instanceCount", "nav_instances", "of", second: "instanceQuota"),
        UiColumn("userCount", "nav_users", "of", second: "userQuota"), status
      ],
      fields: [
        UiField("id", "colId", required: true, createOnly: true, hint: "idHint"), UiField("name", "colName"),
        UiField("plan", "colPlan", "select", options: domainEnumValues!TenantPlan, value: "standard"),
        UiField("status", "colStatus", "select", options: domainEnumValues!TenantStatus, value: "active"),
        UiField("adminUser", "firstAdmin", required: true, createOnly: true, value: "admin"),
        UiField("adminPassword", "initialPassword", "password", true, true),
        UiField("contactEmail", "colEmail", "email"),
        UiField("maxInstances", "colMaxInstances", "number", value: "0", hint: "limitHint"),
        UiField("maxBindings", "colMaxBindings", "number", value: "0", hint: "limitHint"),
        UiField("maxUsers", "colMaxUsers", "number", value: "0", hint: "limitHint"), description
      ], providerOnly: true, confirmDelete: "confirmOffboard"),
    UiResource("audit", "LogEntries", "log", "admin", "history", "", adminScope, adminScope, order: "createdAt", descending: true,
      title: "eventType", filter: "category", filterLabel: "colCategory", filterValues: domainEnumValues!LogCategory,
      columns: [
        created, UiColumn("severity", "colSeverity", "status"), UiColumn("eventType", "colEvent"), UiColumn("message", "colMessage"),
        UiColumn("actor", "colUser")
      ],
      facts: [UiColumn("category", "colCategory", "enum"), UiColumn("subject", "colSubject"), UiColumn("details", "c_details")],
      noEdit: true, noDelete: true)
  ];
}

///
unittest {
  auto m = serviceManagerModel();
  string[] types;
  void known(string text) {
    assert(text.length == 0 || hasWebText("en", text), text);
  }

  foreach (r; uiResources) {
    auto set = m.find(r.set);
    assert(set !is null && set.readScope == r.readScope && set.writeScope == r.writeScope, r.key);
    assert(set.insertable == (r.create.length > 0) && set.updatable == !r.noEdit && set.deletable == !r.noDelete, r.key);
    bool has(string property) {
      return property.length == 0 || set.propertyNames.canFind(property);
    }

    foreach (text; ["nav_" ~ r.key, "one_" ~ r.key, "group_" ~ r.group, r.create, r.filterLabel, r.remove, r.confirmDelete])
      known(text);
    assert(has(r.order) && has(r.title) && has(r.filter) && has(r.locked), r.key);
    foreach (c; r.columns ~ r.facts) {
      assert(has(c.name) && has(c.sub) && has(c.second), r.key ~ "." ~ c.name);
      assert(c.type != "link" || uiResource(c.target) !is null, r.key ~ "." ~ c.name);
      known(c.label);
    }
    foreach (f; r.fields) {
      auto p = set.propertyOf(f.name);
      assert(p.name.length && !p.computed && has(f.sameAs), r.key ~ "." ~ f.name);
      assert(!p.immutable_ || f.createOnly, r.key ~ "." ~ f.name);
      assert(f.source.length == 0 || uiResource(f.source) !is null);
      known(f.label);
      foreach (o; f.options)
        known(f.prefix ~ o);
    }
    foreach (v; r.filterValues)
      known("enum_" ~ v);
    foreach (a; r.actions) {
      assert(m.findAction(a.name) !is null, a.name);
      known(a.label);
    }
    foreach (rel; r.related)
      assert(m.find(uiResource(rel.key).set).propertyNames.canFind(rel.property), r.key ~ " → " ~ rel.key);
    assert(!types.canFind(r.type));
    types ~= r.type;
  }
}
