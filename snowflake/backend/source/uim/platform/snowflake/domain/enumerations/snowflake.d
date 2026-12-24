/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the Snowflake model and the state machines of its resources: which
/// state may follow which (nextStates), one table per resource.
module uim.platform.snowflake.domain.enumerations.snowflake;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// State of a provisioned Snowflake account.
enum AccountStatus : string {
  pending = "pending", /// ordered, waiting for its activation
  processing = "processing",
  active = "active",
  inactive = "inactive",
  failed = "failed",
  suspended = "suspended"
}

/// State of a zero-copy connector between an account and SAP Business Data Cloud.
enum ConnectorStatus : string {
  pending = "pending", /// invited
  enrolling = "enrolling",
  active = "active",
  error_ = "error",
  revoked = "revoked"
}

/// Size of a virtual warehouse; every step doubles the credits per hour.
enum WarehouseSize : string {
  xsmall = "X-Small",
  small = "Small",
  medium = "Medium",
  large = "Large",
  xlarge = "X-Large",
  x2large = "2X-Large",
  x3large = "3X-Large",
  x4large = "4X-Large",
  x5large = "5X-Large",
  x6large = "6X-Large"
}

/// State of a virtual warehouse.
enum WarehouseStatus : string {
  started = "started",
  suspended = "suspended",
  resizing = "resizing",
  starting = "starting",
  stopping = "stopping"
}

/// State of a database; a dropped one can be restored within its retention.
enum DatabaseStatus : string {
  active = "active",
  inactive = "inactive",
  dropped = "dropped"
}

/// State of a data product share.
enum ShareStatus : string {
  pending = "pending",
  sharing = "sharing",
  active = "active",
  error_ = "error",
  revoked = "revoked",
  syncing = "syncing"
}

/// State of a request for a new account.
enum ProvisioningStatus : string {
  pending = "pending",
  processing = "processing",
  completed = "completed",
  failed = "failed",
  cancelled = "cancelled"
}

/// Privileges a Snowflake role can grant.
enum PrivilegeType : string {
  usage = "USAGE",
  select = "SELECT",
  insert = "INSERT",
  update = "UPDATE",
  delete_ = "DELETE",
  createTable = "CREATE TABLE",
  createSchema = "CREATE SCHEMA",
  monitor = "MONITOR",
  operate = "OPERATE",
  modify = "MODIFY"
}

/// The states that may follow a state.
AccountStatus[] nextStates(AccountStatus s) pure {
  alias A = AccountStatus;
  final switch (s) {
  case A.pending:
    return [A.processing, A.active, A.failed];
  case A.processing:
    return [A.active, A.failed];
  case A.active:
    return [A.suspended, A.inactive];
  case A.inactive:
    return [A.active];
  case A.suspended:
    return [A.active, A.inactive];
  case A.failed:
    return [A.pending, A.processing, A.active];
  }
}

/// ditto
ConnectorStatus[] nextStates(ConnectorStatus s) pure {
  alias C = ConnectorStatus;
  final switch (s) {
  case C.pending:
    return [C.enrolling, C.active, C.error_, C.revoked];
  case C.enrolling:
    return [C.active, C.error_, C.revoked];
  case C.active:
    return [C.error_, C.revoked];
  case C.error_:
    return [C.enrolling, C.active, C.revoked];
  case C.revoked:
    return [C.pending];
  }
}

/// ditto
WarehouseStatus[] nextStates(WarehouseStatus s) pure {
  alias W = WarehouseStatus;
  final switch (s) {
  case W.started:
    return [W.suspended, W.stopping, W.resizing];
  case W.suspended:
    return [W.started, W.starting, W.resizing];
  case W.resizing:
    return [W.started, W.suspended];
  case W.starting:
    return [W.started, W.suspended];
  case W.stopping:
    return [W.suspended];
  }
}

/// ditto
DatabaseStatus[] nextStates(DatabaseStatus s) pure {
  alias D = DatabaseStatus;
  final switch (s) {
  case D.active:
    return [D.inactive, D.dropped];
  case D.inactive:
    return [D.active, D.dropped];
  case D.dropped:
    return [D.active];
  }
}

/// ditto
ShareStatus[] nextStates(ShareStatus s) pure {
  alias H = ShareStatus;
  final switch (s) {
  case H.pending:
    return [H.sharing, H.active, H.syncing, H.error_, H.revoked];
  case H.sharing:
    return [H.active, H.error_, H.revoked];
  case H.active:
    return [H.syncing, H.error_, H.revoked];
  case H.syncing:
    return [H.active, H.error_, H.revoked];
  case H.error_:
    return [H.syncing, H.active, H.revoked];
  case H.revoked:
    return [H.pending];
  }
}

/// ditto
ProvisioningStatus[] nextStates(ProvisioningStatus s) pure {
  alias P = ProvisioningStatus;
  final switch (s) {
  case P.pending:
    return [P.processing, P.completed, P.failed, P.cancelled];
  case P.processing:
    return [P.completed, P.failed];
  case P.failed:
    return [P.processing];
  case P.completed:
  case P.cancelled:
    return [];
  }
}

/// May a resource go from one state to the other?
bool canTransition(E)(E from, E to) pure if (is(E == enum)) {
  return nextStates(from).canFind(to);
}

/// Completed, failed and cancelled requests are done.
bool isFinished(ProvisioningStatus s) pure {
  return s == ProvisioningStatus.completed || s == ProvisioningStatus.failed || s == ProvisioningStatus.cancelled;
}

/// Does the warehouse consume credits?
bool isRunning(WarehouseStatus s) pure {
  return s == WarehouseStatus.started || s == WarehouseStatus.resizing;
}

/// Credits per hour of a running warehouse: 1 (X-Small) … 512 (6X-Large).
int creditsPerHour(WarehouseSize size) pure {
  import std.traits : EnumMembers;

  int credits = 1;
  static foreach (m; EnumMembers!WarehouseSize) {
    if (size == m)
      return credits;
    credits *= 2;
  }
  assert(false);
}

///
unittest {
  assert(canTransition(AccountStatus.pending, AccountStatus.active) && !canTransition(AccountStatus.active, AccountStatus.pending));
  assert(!canTransition(ConnectorStatus.revoked, ConnectorStatus.active), "a revoked connector starts over");
  assert(canTransition(DatabaseStatus.dropped, DatabaseStatus.active) && !canTransition(DatabaseStatus.dropped, DatabaseStatus.inactive));
  assert(!canTransition(ProvisioningStatus.completed, ProvisioningStatus.failed) && isFinished(ProvisioningStatus.failed));
  assert(!canTransition(ShareStatus.active, ShareStatus.active));
  assert(isRunning(WarehouseStatus.started) && !isRunning(WarehouseStatus.suspended));
  assert(creditsPerHour(WarehouseSize.xsmall) == 1 && creditsPerHour(WarehouseSize.large) == 8
      && creditsPerHour(WarehouseSize.x6large) == 512);
}
