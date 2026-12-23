/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive).
module uim.platform.dms_integration.domain.enumerations.dms;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

// ── repositories ────────────────────────────────────────────────────────────

/// Where the documents of a repository live: in the service (managed) or in
/// a connected system reached via CMIS.
enum RepositoryType : string {
  managed = "managed", /// stored by the service
  external = "external", /// any CMIS 1.1 repository
  sharepoint = "sharepoint", /// Microsoft SharePoint (CMIS)
  googleWorkspace = "googleWorkspace", /// Google Drive (CMIS bridge)
  openText = "openText", /// OpenText Documentum / Content Server
  s4hanaDms = "s4hanaDms", /// SAP S/4HANA Document Management (DMS)
  other = "other"
}

/// Does the type reach a remote system (and therefore need an address)?
bool isRemote(RepositoryType t) pure {
  return t != RepositoryType.managed;
}

/// active: usable; maintenance: read only; inactive: switched off.
enum RepositoryStatus : string {
  active = "active",
  maintenance = "maintenance",
  inactive = "inactive"
}

/// The CMIS version a connected repository speaks.
enum CmisVersion : string {
  none = "none", /// managed repositories
  v10 = "1.0",
  v11 = "1.1"
}

// ── folders ─────────────────────────────────────────────────────────────────

enum FolderType : string {
  standard = "standard",
  system = "system", /// created by the service; cannot be changed by users
  archive = "archive", /// documents moved here are archived
  inbox = "inbox" /// drop zone for new uploads
}

// ── documents ───────────────────────────────────────────────────────────────

/// draft → active → obsolete …; any → archived → draft (restore).
enum DocumentStatus : string {
  draft = "draft",
  active = "active",
  obsolete = "obsolete",
  archived = "archived"
}

/// The business classification of a document.
enum DocumentType : string {
  generic = "generic",
  contract = "contract",
  invoice = "invoice",
  specification = "specification",
  drawing = "drawing",
  report = "report",
  policy = "policy",
  image = "image"
}

/// How confidential a document is (shown to readers, used by permissions).
enum Confidentiality : string {
  public_ = "public",
  internal = "internal",
  confidential = "confidential",
  strictlyConfidential = "strictlyConfidential"
}

// ── permissions ─────────────────────────────────────────────────────────────

/// Who an access control entry is for.
enum PrincipalType : string {
  user = "user",
  group = "group",
  role = "role",
  everyone = "everyone"
}

/// What an access control entry allows (CMIS: cmis:read, cmis:write, cmis:all).
enum PermissionLevel : string {
  read = "read",
  write = "write",
  delete_ = "delete",
  all = "all"
}

/// The rank of a level: all ⊃ delete ⊃ write ⊃ read.
int levelRank(PermissionLevel l) pure {
  final switch (l) {
  case PermissionLevel.read:
    return 1;
  case PermissionLevel.write:
    return 2;
  case PermissionLevel.delete_:
    return 3;
  case PermissionLevel.all:
    return 4;
  }
}

// ── tenants, notifications, audit log ───────────────────────────────────────

/// Subscription plan of a tenant (default quotas).
enum TenantPlan : string {
  free = "free",
  standard = "standard",
  enterprise = "enterprise"
}

/// A suspended tenant cannot log in or call the service.
enum TenantStatus : string {
  active = "active",
  suspended = "suspended"
}

/// Urgency of a notification of the header.
enum NotificationPriority : string {
  low = "low",
  medium = "medium",
  high = "high"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, tokens
  administration = "administration", /// users, roles, tenants, log purge
  configuration = "configuration", /// repositories, permissions, files
  content = "content", /// folders, documents: created, changed, checked in, archived
  system = "system" /// start, demo content, housekeeping
}

///
unittest {
  assert(isRemote(RepositoryType.sharepoint) && !isRemote(RepositoryType.managed));
  assert(cast(string) PermissionLevel.delete_ == "delete" && cast(string) CmisVersion.v11 == "1.1");
  assert(levelRank(PermissionLevel.all) > levelRank(PermissionLevel.write));
}
