/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): service instances and private endpoints
/// Read / Manage (the approval workflow and suspending are actions);
/// bindings Read / Bind; users, roles, the audit log and the tenants Admin.
/// Passwords are write-only; computed values are marked as such. Times are
/// Edm.DateTimeOffset.
module uim.platform.private_link.presentation.odata.model;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.privatelink";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("roles" + "rolesText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

ODataServiceModel privateLinkModel() {
  auto m = new ODataServiceModel(odataNamespace, "PrivateLinkService", "Private Link");
  // ── connectivity ────────────────────────────────────────────────────────
  audited(listed(m.entitySet("ServiceInstances", "ServiceInstance")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("iaasProvider", Edm.string_, "IaaS Provider")
      .property("resourceId", Edm.string_, "Resource ID")
      .property("plan", Edm.string_, "Plan")
      .property("region", Edm.string_, "Region")
      .property("subaccountId", Edm.string_, "Subaccount"), "labels", "Labels")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("suspended", Edm.boolean, "Suspended")
      .property("privateEndpointId", Edm.string_, "Current Endpoint")
      .property("hostname", Edm.string_, "Host Name")
      .property("privateIpAddress", Edm.string_, "Private IP Address")
      .property("port", Edm.int32, "Port")
      .property("endpoints", Edm.int32, "Endpoints")
      .property("activeBindings", Edm.int32, "Active Bindings")
      .computed("status", "statusMessage", "suspended", "privateEndpointId", "hostname", "privateIpAddress", "port",
        "endpoints", "activeBindings"))
    .writable()
    .titled("Service Instance", "Service Instances", "name", "description")
    .columns("name", "iaasProvider", "region", "plan", "status", "endpoints", "activeBindings", "updatedAt")
    .filters("iaasProvider", "status", "plan", "region")
    .scopes(readScope, manageScope);
  audited(m.entitySet("PrivateEndpoints", "PrivateEndpoint")
      .property("id", Edm.string_, "ID", false)
      .property("serviceInstanceId", Edm.string_, "Service Instance")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("requestMessage", Edm.string_, "Request Message")
      .property("privateIpAddress", Edm.string_, "Private IP Address")
      .property("hostname", Edm.string_, "Host Name")
      .property("port", Edm.int32, "Port")
      .property("providerEndpointId", Edm.string_, "Provider Endpoint")
      .property("iaasProvider", Edm.string_, "IaaS Provider")
      .property("region", Edm.string_, "Region")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("approvedAt", Edm.dateTimeOffset, "Approved")
      .property("statusChangedAt", Edm.dateTimeOffset, "Status Changed")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("activeBindings", Edm.int32, "Active Bindings")
      .property("serviceInstanceName", Edm.string_, "Service Instance Name")
      .computed("iaasProvider", "region", "status", "statusMessage", "approvedAt", "statusChangedAt", "nextStatuses",
        "activeBindings", "serviceInstanceName"))
    .writable()
    .titled("Private Endpoint", "Private Endpoints", "name", "hostname")
    .columns("name", "serviceInstanceName", "status", "privateIpAddress", "hostname", "port", "statusChangedAt")
    .filters("serviceInstanceId", "status", "iaasProvider")
    .scopes(readScope, manageScope);
  audited(m.entitySet("ServiceBindings", "ServiceBinding")
      .property("id", Edm.string_, "ID", false)
      .property("serviceInstanceId", Edm.string_, "Service Instance")
      .property("name", Edm.string_, "Name")
      .property("applicationId", Edm.string_, "Application")
      .property("description", Edm.string_, "Description")
      .property("privateEndpointId", Edm.string_, "Private Endpoint")
      .property("hostname", Edm.string_, "Host Name")
      .property("privateIpAddress", Edm.string_, "Private IP Address")
      .property("port", Edm.int32, "Port")
      .property("status", Edm.string_, "Status")
      .property("revokedAt", Edm.dateTimeOffset, "Revoked")
      .property("credentials", Edm.string_, "Credentials (JSON)")
      .property("serviceInstanceName", Edm.string_, "Service Instance Name")
      .computed("privateEndpointId", "hostname", "privateIpAddress", "port", "status", "revokedAt", "credentials",
        "serviceInstanceName"))
    .writable()
    .titled("Service Binding", "Service Bindings", "name", "applicationId")
    .columns("name", "applicationId", "serviceInstanceName", "hostname", "port", "status", "createdAt")
    .filters("serviceInstanceId", "applicationId", "status")
    .scopes(readScope, bindScope);
  // ── multi tenancy ───────────────────────────────────────────────────────
  audited(m.entitySet("Tenants", "Tenant")
      .property("id", Edm.string_, "Tenant", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("plan", Edm.string_, "Plan")
      .property("status", Edm.string_, "Status")
      .property("adminUser", Edm.string_, "Administrator")
      .property("adminPassword", Edm.string_, "Administrator Password")
      .property("contactEmail", Edm.string_, "Contact E-Mail")
      .property("maxInstances", Edm.int32, "Max. Service Instances")
      .property("maxBindings", Edm.int32, "Max. Bindings")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("instanceQuota", Edm.int32, "Instance Quota")
      .property("bindingQuota", Edm.int32, "Binding Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("instances", Edm.int32, "Service Instances")
      .property("users", Edm.int32, "Users")
      .computed("instanceQuota", "bindingQuota", "userQuota", "instances", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "instances", "users", "adminUser")
    .filters("plan", "status")
    .scopes(adminScope, adminScope);
  // ── identity and access management ──────────────────────────────────────
  audited(listed(listed(m.entitySet("Users", "User")
      .property("id", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("language", Edm.string_, "Language")
      .property("password", Edm.string_, "Password"), "roles", "Roles"), "scopes", "Scopes")
      .property("locked", Edm.boolean, "Locked")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .computed("scopes", "temporarilyLocked", "failedLogins", "lastLoginAt"))
    .writable()
    .titled("User", "Users", "id", "displayName")
    .columns("id", "displayName", "email", "rolesText", "language", "locked", "lastLoginAt")
    .filters("locked", "language")
    .scopes(adminScope, adminScope);
  audited(listed(m.entitySet("Roles", "Role")
      .property("id", Edm.string_, "Role", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("userCount", Edm.int32, "Users")
      .computed("builtIn", "userCount"))
    .writable()
    .titled("Role", "Roles", "name", "description")
    .columns("id", "name", "scopesText", "builtIn", "userCount")
    .filters("builtIn")
    .scopes(adminScope, adminScope);
  audited(m.entitySet("LogEntries", "LogEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("eventType", Edm.string_, "Event")
      .property("subject", Edm.string_, "Subject")
      .property("actor", Edm.string_, "User")
      .property("message", Edm.string_, "Message")
      .property("details", Edm.string_, "Details"))
    .writable(false, false, false)
    .titled("Log Entry", "Audit Log", "message", "eventType")
    .columns("createdAt", "severity", "category", "eventType", "actor", "message")
    .filters("category", "severity", "eventType", "actor", "subject")
    .scopes(adminScope, adminScope);

  // ── statistics ──────────────────────────────────────────────────────────
  auto stats = m.singletonSet("Statistics", "Statistic").keyed("tenantId")
    .property("tenantId", Edm.string_, "Tenant", false);
  foreach (name; statisticNames)
    stats.property(name, Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("ApproveEndpoint", "PrivateEndpoint").parameter("id", Edm.string_, false).parameter("privateIpAddress")
    .parameter("hostname").parameter("port", Edm.int32).parameter("providerEndpointId").parameter("message")
    .labelled("Approve").requires(manageScope);
  m.action("RejectEndpoint", "PrivateEndpoint").parameter("id", Edm.string_, false).parameter("message")
    .labelled("Reject").requires(manageScope);
  m.action("SetEndpointStatus", "PrivateEndpoint").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).parameter("message").labelled("Change State").requires(manageScope);
  m.action("SuspendInstance", "ServiceInstance").parameter("id", Edm.string_, false).parameter("reason")
    .labelled("Suspend").requires(manageScope);
  m.action("ResumeInstance", "ServiceInstance").parameter("id", Edm.string_, false).labelled("Resume")
    .requires(manageScope);
  m.action("ResolveInstance", "PrivateEndpoint").parameter("id", Edm.string_, false).labelled("Resolve")
    .requires(readScope);
  m.action("RevokeBinding", "ServiceBinding").parameter("id", Edm.string_, false).labelled("Revoke")
    .requires(bindScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["instances", "endpoints", "bindings"];
enum string[] housekeepingResultNames = ["logEntries", "bindings"];

/// "bindingsLast24h" → "Bindings (24 h)", "availabilityPercent" → "Availability (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Percent": " (%)"])
    if (name.endsWith(unit)) {
      name = name[0 .. $ - unit.length];
      suffix = text;
    }
  string label;
  foreach (i, dchar c; name) {
    if (i == 0)
      label ~= toUpper(c);
    else {
      if (isUpper(c))
        label ~= ' ';
      label ~= c;
    }
  }
  return label ~ suffix;
}

///
unittest {
  import std.traits : FieldNameTuple;

  auto m = privateLinkModel();
  m.validate();
  assert(m.has("ServiceInstances") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("ServiceInstances").propertyOf("status").computed && !m.find("PrivateEndpoints").propertyOf("hostname").computed);
  assert(m.findAction("ApproveEndpoint").returnEdmType == "uim.privatelink.PrivateEndpoint");
  assert(statisticLabel("bindingsLast24h") == "Bindings (24 h)" && statisticLabel("availabilityPercent") == "Availability (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
