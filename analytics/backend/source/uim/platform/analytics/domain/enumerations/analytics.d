/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation (parse with parseDomainEnum, case and "-"/"_" insensitive).
module uim.platform.analytics.domain.enumerations.analytics;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

// ── data connections ────────────────────────────────────────────────────────

/// The kind of source system a connection reaches (SAP Analytics Cloud style).
enum ConnectionType : string {
  datasphere = "datasphere", /// SAP Datasphere (live)
  hana = "hana", /// SAP HANA (live)
  s4hana = "s4hana", /// SAP S/4HANA (live or import)
  bw = "bw", /// SAP BW/4HANA (live)
  odata = "odata", /// any OData v2/v4 service (import)
  sql = "sql", /// a JDBC database (import)
  file = "file" /// uploaded files (CSV, Excel) — needs no address
}

/// Does the type reach a remote system (and therefore need an address)?
bool isRemote(ConnectionType t) pure {
  return t != ConnectionType.file;
}

/// live: queries run in the source system; import: data is copied.
enum ConnectionMode : string {
  live = "live",
  import_ = "import"
}

/// active → (check fails) → error → (check succeeds) → active; inactive: switched off.
enum ConnectionStatus : string {
  active = "active",
  inactive = "inactive",
  error = "error"
}

enum AuthenticationType : string {
  none = "none",
  basic = "basic",
  oauth2 = "oauth2",
  sso = "sso"
}

// ── insight assets ──────────────────────────────────────────────────────────

/// What an asset is (stories, dashboards, models, planning views, datasets).
enum AssetKind : string {
  story = "story",
  dashboard = "dashboard",
  model = "model",
  planning = "planning",
  dataset = "dataset"
}

/// draft → published → draft (unpublish) …; draft/published → archived → draft (restore).
enum AssetStatus : string {
  draft = "draft",
  published = "published",
  archived = "archived"
}

/// Who sees a published asset.
enum AssetVisibility : string {
  private_ = "private", /// owner only (and administrators)
  team = "team", /// every user of the tenant
  public_ = "public" /// also embeddable / shareable by link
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
  configuration = "configuration", /// data connections, files
  content = "content", /// assets: created, changed, published, archived
  system = "system" /// start, demo content, housekeeping
}

///
unittest {
  assert(isRemote(ConnectionType.hana) && !isRemote(ConnectionType.file));
  assert(cast(string) ConnectionMode.import_ == "import");
  assert(cast(string) AssetVisibility.private_ == "private");
}
