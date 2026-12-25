/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the PostgreSQL model and the state machines of its resources: which
/// state may follow which (nextStates), one table per resource.
module uim.platform.postgres.domain.enumerations.postgres;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// State of a service instance.
enum InstanceStatus : string {
  provisioning = "provisioning", /// ordered, waiting for its activation
  active = "active",
  updating = "updating",
  stopped = "stopped",
  failed = "failed"
}

/// Feature class of a service plan. Premium instances run in several zones.
enum PlanTier : string {
  standard = "standard",
  premium = "premium"
}

/// The infrastructure an instance runs on.
enum Hyperscaler : string {
  aws = "aws",
  azure = "azure",
  gcp = "gcp",
  alicloud = "alicloud"
}

/// Major version of the PostgreSQL engine (in ascending order).
enum PostgresVersion : string {
  v13 = "13",
  v14 = "14",
  v15 = "15",
  v16 = "16",
  v17 = "17"
}

/// State of a service binding; a revoked one stays revoked.
enum BindingStatus : string {
  active = "active",
  expired = "expired",
  revoked = "revoked",
  failed = "failed"
}

/// The sslmode of the connections of a binding (libpq).
enum SslMode : string {
  disable = "disable",
  allow = "allow",
  prefer = "prefer",
  require = "require",
  verifyCa = "verify-ca",
  verifyFull = "verify-full"
}

/// These modes refuse unencrypted connections.
bool needsSsl(SslMode m) pure {
  return m == SslMode.require || m == SslMode.verifyCa || m == SslMode.verifyFull;
}

/// State of a user inside a database instance.
enum DatabaseUserStatus : string {
  active = "active",
  inactive = "inactive",
  locked = "locked"
}

/// What a database user may do.
enum DatabaseRole : string {
  readonly = "readonly",
  readwrite = "readwrite",
  admin = "admin",
  replication = "replication"
}

enum ExtensionStatus : string {
  enabled = "enabled",
  disabled = "disabled",
  failed = "failed"
}

/// State of a backup policy: succeeded, failed and running tell about the last backup.
enum BackupStatus : string {
  enabled = "enabled", /// waiting for the first backup
  disabled = "disabled",
  running = "running",
  succeeded = "succeeded",
  failed = "failed"
}

enum MaintenanceStatus : string {
  scheduled = "scheduled",
  inProgress = "in_progress",
  completed = "completed",
  cancelled = "cancelled"
}

enum Weekday : string {
  monday = "Monday",
  tuesday = "Tuesday",
  wednesday = "Wednesday",
  thursday = "Thursday",
  friday = "Friday",
  saturday = "Saturday",
  sunday = "Sunday"
}

/// Statement classes of the audit log of an instance.
enum AuditLogLevel : string {
  ddl = "DDL",
  dml = "DML",
  role = "ROLE",
  read = "READ",
  write = "WRITE",
  function_ = "FUNCTION",
  misc = "MISC"
}

/// The states that may follow a state.
InstanceStatus[] nextStates(InstanceStatus s) pure {
  alias I = InstanceStatus;
  final switch (s) {
  case I.provisioning:
    return [I.active, I.failed];
  case I.active:
    return [I.updating, I.stopped, I.failed];
  case I.updating:
    return [I.active, I.failed];
  case I.stopped:
    return [I.active, I.failed];
  case I.failed:
    return [I.provisioning, I.active, I.stopped];
  }
}

/// ditto
BindingStatus[] nextStates(BindingStatus s) pure {
  alias B = BindingStatus;
  final switch (s) {
  case B.active:
    return [B.revoked, B.expired, B.failed];
  case B.expired:
  case B.failed:
    return [B.active, B.revoked];
  case B.revoked:
    return [];
  }
}

/// ditto
DatabaseUserStatus[] nextStates(DatabaseUserStatus s) pure {
  alias U = DatabaseUserStatus;
  final switch (s) {
  case U.active:
    return [U.inactive, U.locked];
  case U.inactive:
    return [U.active, U.locked];
  case U.locked:
    return [U.active, U.inactive];
  }
}

/// ditto
ExtensionStatus[] nextStates(ExtensionStatus s) pure {
  alias X = ExtensionStatus;
  final switch (s) {
  case X.enabled:
    return [X.disabled, X.failed];
  case X.disabled:
    return [X.enabled, X.failed];
  case X.failed:
    return [X.enabled, X.disabled];
  }
}

/// ditto
BackupStatus[] nextStates(BackupStatus s) pure {
  alias B = BackupStatus;
  final switch (s) {
  case B.enabled:
    return [B.running, B.disabled];
  case B.running:
    return [B.succeeded, B.failed];
  case B.succeeded:
    return [B.running, B.disabled];
  case B.failed:
    return [B.running, B.disabled];
  case B.disabled:
    return [B.enabled];
  }
}

/// ditto
MaintenanceStatus[] nextStates(MaintenanceStatus s) pure {
  alias M = MaintenanceStatus;
  final switch (s) {
  case M.scheduled:
    return [M.inProgress, M.cancelled];
  case M.inProgress:
    return [M.completed, M.scheduled];
  case M.completed:
    return [M.scheduled, M.inProgress, M.cancelled];
  case M.cancelled:
    return [M.scheduled];
  }
}

/// May a resource go from one state to the other?
bool canTransition(E)(E from, E to) pure if (is(E == enum)) {
  return nextStates(from).canFind(to);
}

/// Expired and revoked bindings no longer give access.
bool isEnded(BindingStatus s) pure {
  return s == BindingStatus.expired || s == BindingStatus.revoked;
}

/// The canonical values of a list, without duplicates, in the order of the enumeration.
string[] normalizeValues(E)(const string[] values, string field) {
  auto wanted = values.map!(v => parseDomainEnum!E(v, field)).array;
  return domainEnumValues!E.filter!(v => wanted.canFind(cast(E) v)).array;
}

///
unittest {
  assert(canTransition(InstanceStatus.provisioning, InstanceStatus.active) && !canTransition(InstanceStatus.active,
      InstanceStatus.provisioning));
  assert(nextStates(BindingStatus.revoked).length == 0, "a revoked binding stays revoked");
  assert(!canTransition(BackupStatus.disabled, BackupStatus.succeeded));
  assert(canTransition(MaintenanceStatus.inProgress, MaintenanceStatus.completed));
  assert(!canTransition(ExtensionStatus.enabled, ExtensionStatus.enabled));
  assert(isEnded(BindingStatus.expired) && !isEnded(BindingStatus.failed));
  assert(normalizeValues!DatabaseRole(["ReadWrite", "readonly", "READWRITE"], "roles") == ["readonly", "readwrite"]);
  assert(failsWith(PostgresErrorKind.invalid, () { normalizeValues!DatabaseRole(["root"], "roles"); }));
}
