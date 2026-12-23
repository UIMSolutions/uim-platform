/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): repositories and permissions Read /
/// Manage; folders and documents Read / Write (deleting needs Manage, the
/// use cases check it); versions Read (created by CheckInDocument); users,
/// roles, the audit log and the tenants Admin. The properties of the
/// document management entities follow the entities at compile time
/// (labels: catalog keys "field.…"). Password fields are write-only; computed values
/// (names, counts) are marked as such. Times are Edm.DateTimeOffset.
module uim.platform.dms_integration.presentation.odata.model;

import std.traits : FieldNameTuple;
import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.dms";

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

/// The attributes every entity has (see audited).
private enum string[] commonAttributes = ["id", "tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy"];

/// Label of a property: the field text of the catalog, else its name in words.
private string labelOf(string name) {
  auto key = "field." ~ name;
  auto text = catalogText("en", key);
  return text == key ? statisticLabel(name) : text;
}

/// An entity set with the attributes of an entity.
private ODataEntitySetDef entity(E)(ODataServiceModel m, string set, string type, string label) {
  auto s = m.entitySet(set, type).property("id", Edm.string_, label, false);
  static foreach (name; FieldNameTuple!E) {
    static if (!commonAttributes.canFind(name)) {
      {
        alias M = typeof(__traits(getMember, E, name));
        enum api = apiName(name);
        static if (is(M == bool))
          s.property(api, Edm.boolean, labelOf(api));
        else static if (is(M == long) && api.endsWith("At"))
          s.property(api, Edm.dateTimeOffset, labelOf(api));
        else static if (is(M == long) && api.endsWith("Bytes"))
          s.property(api, Edm.int64, labelOf(api));
        else static if (is(M == long) || is(M == int))
          s.property(api, Edm.int32, labelOf(api));
        else static if (is(M == string[]))
          listed(s, api, labelOf(api));
        else // text, enumeration or reference
          s.property(api, Edm.string_, labelOf(api));
      }
    }
  }
  return s;
}

/// Computed names of references.
private ODataEntitySetDef names(ODataEntitySetDef set, string[] properties...) {
  foreach (p; properties)
    set.property(p, Edm.string_, statisticLabel(p)).computed(p);
  return set;
}

/// Computed counts.
private ODataEntitySetDef counts(ODataEntitySetDef set, string[] properties...) {
  foreach (p; properties)
    set.property(p, Edm.int32, statisticLabel(p)).computed(p);
  return set;
}

ODataServiceModel dmsModel() {
  auto m = new ODataServiceModel(odataNamespace, "DmsService", "Document Management");
  // ── document management ────────────────────────────────────────────────
  audited(counts(entity!ContentRepository(m, "Repositories", "Repository", "Repository")
      .computed("lastCheckedAt", "lastError"), "folders", "documents")
      .property("usedBytes", Edm.int64, "Used Bytes").computed("usedBytes"))
    .writable()
    .titled("Repository", "Repositories", "name", "description")
    .columns("name", "repositoryType", "status", "isDefault", "documents", "usedBytes", "lastCheckedAt")
    .filters("repositoryType", "status", "cmisVersion")
    .scopes(readScope, manageScope);
  audited(counts(names(entity!Folder(m, "Folders", "Folder", "Folder").computed("path", "depth"), "repositoryName",
      "parentFolderName"), "subFolders", "documents"))
    .writable()
    .titled("Folder", "Folders", "name", "path")
    .columns("name", "path", "repositoryName", "folderType", "documents", "subFolders")
    .filters("repositoryId", "parentFolderId", "folderType")
    .scopes(readScope, editScope);
  audited(names(entity!Document(m, "Documents", "Document", "Document")
      .computed("status", "fileName", "mimeType", "sizeBytes", "checksum", "contentFileId", "majorVersion",
        "minorVersion", "versionCount", "checkedOutBy", "checkedOutAt")
      .property("versionLabel", Edm.string_, "Version").property("checkedOut", Edm.boolean, "Checked Out")
      .property("hasContent", Edm.boolean, "Content").computed("versionLabel", "checkedOut", "hasContent"),
      "repositoryName", "folderPath"))
    .writable()
    .titled("Document", "Documents", "name", "description")
    .columns("name", "documentType", "status", "versionLabel", "folderPath", "checkedOutBy", "updatedAt")
    .filters("repositoryId", "folderId", "documentType", "status", "confidentiality", "checkedOutBy")
    .scopes(readScope, editScope);
  audited(names(entity!DocumentVersion(m, "DocumentVersions", "DocumentVersion", "Version"), "documentName"))
    .writable(false, false, false)
    .titled("Version", "Versions", "versionLabel", "comment")
    .columns("documentName", "versionLabel", "isMajorVersion", "comment", "fileName", "sizeBytes", "createdAt",
      "createdBy")
    .filters("documentId", "repositoryId", "isMajorVersion")
    .scopes(readScope, readScope);
  audited(names(entity!Permission(m, "Permissions", "Permission", "Permission"), "targetKind", "targetName"))
    .writable()
    .titled("Permission", "Permissions", "principalId", "level")
    .columns("principalType", "principalId", "level", "targetKind", "targetName", "validTo")
    .filters("repositoryId", "folderId", "documentId", "principalType", "level")
    .scopes(readScope, manageScope);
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
      .property("maxRepositories", Edm.int32, "Max. Repositories")
      .property("maxDocuments", Edm.int32, "Max. Documents")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("repositoryQuota", Edm.int32, "Repository Quota")
      .property("documentQuota", Edm.int32, "Document Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("repositories", Edm.int32, "Repositories")
      .property("documents", Edm.int32, "Documents")
      .property("users", Edm.int32, "Users")
      .computed("repositoryQuota", "documentQuota", "userQuota", "repositories", "documents", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "repositories", "documents", "users", "adminUser")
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
    stats.property(name, name.endsWith("Bytes") ? Edm.int64 : Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  m.complexType("RepositoryCheckResult").property("repositoryId", Edm.string_, "Repository")
    .property("ok", Edm.boolean, "OK").property("status", Edm.string_, "Status").property("message", Edm.string_, "Message");
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("CheckRepository", "RepositoryCheckResult").parameter("id", Edm.string_, false).labelled("Check")
    .requires(manageScope);
  m.action("CheckOutDocument", "Document").parameter("id", Edm.string_, false).labelled("Check Out").requires(editScope);
  m.action("CancelCheckOut", "Document").parameter("id", Edm.string_, false).labelled("Cancel Check-Out")
    .requires(editScope);
  m.action("CheckInDocument", "Document").parameter("id", Edm.string_, false).parameter("major", Edm.boolean)
    .parameter("comment").labelled("Check In").requires(editScope);
  m.action("ActivateDocument", "Document").parameter("id", Edm.string_, false).labelled("Release").requires(editScope);
  m.action("ObsoleteDocument", "Document").parameter("id", Edm.string_, false).labelled("Mark Obsolete")
    .requires(editScope);
  m.action("ArchiveDocument", "Document").parameter("id", Edm.string_, false).labelled("Archive").requires(manageScope);
  m.action("RestoreDocument", "Document").parameter("id", Edm.string_, false).labelled("Restore").requires(manageScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = [FieldNameTuple!SeedResult];
enum string[] housekeepingResultNames = [FieldNameTuple!HousekeepingResult];

/// "checkInsLast24h" → "Check Ins (24 h)", "spoolPercent" → "Spool (%)"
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
  auto m = dmsModel();
  m.validate();
  assert(m.has("Documents") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Repositories").propertyOf("documents").computed && !m.find("Repositories").propertyOf("externalUrl").computed);
  assert(m.find("Documents").propertyOf("status").computed && !m.find("Documents").propertyOf("documentType").computed);
  assert(m.find("Documents").propertyOf("sizeBytes").type == Edm.int64 && m.find("Documents").propertyOf("majorVersion").type == Edm.int32);
  assert(m.find("Documents").propertyOf("validTo").label == "Valid to" && m.find("Folders").propertyOf("path").computed);
  assert(m.findAction("CheckInDocument").returnEdmType == "uim.dms.Document");
  assert(statisticLabel("checkInsLast24h") == "Check Ins (24 h)" && statisticLabel("spoolPercent") == "Spool (%)");
}
