/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Life cycles of the compute resources (the platform's control plane is
/// simulated: an operation moves the resource through its transitional
/// states at once).
///
/// Cluster:
///   terminated | error ──start──▶ pending ──▶ running
///   running ──restart──▶ restarting ──▶ running
///   running ──resize──▶ resizing ──▶ running
///   pending | running | restarting | resizing | error ──terminate──▶ terminating ──▶ terminated
///   pending | running | restarting | resizing ──▶ error
///
/// SQL warehouse:
///   stopped ──start──▶ starting ──▶ running ──stop──▶ stopping ──▶ stopped
///
/// Workspace: provisioning → running | failed;  running ⇄ stopped;  failed → provisioning
module uim.platform.databricks.domain.services.compute;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

bool canTransition(ClusterState from, ClusterState to) pure {
  final switch (from) {
  case ClusterState.terminated:
    return to == ClusterState.pending;
  case ClusterState.pending:
    return to == ClusterState.running || to == ClusterState.terminating || to == ClusterState.error_;
  case ClusterState.running:
    return to == ClusterState.restarting || to == ClusterState.resizing || to == ClusterState.terminating
      || to == ClusterState.error_;
  case ClusterState.restarting:
  case ClusterState.resizing:
    return to == ClusterState.running || to == ClusterState.terminating || to == ClusterState.error_;
  case ClusterState.terminating:
    return to == ClusterState.terminated;
  case ClusterState.error_:
    return to == ClusterState.pending || to == ClusterState.terminating;
  }
}

/// Move a cluster to a new state (throws ruleViolation) and keep the time
/// stamps consistent.
void transition(ref Cluster c, ClusterState to, long now, string message = "") {
  if (!canTransition(c.state, to))
    throw DbxException.ruleViolation("rule.clusterTransition", cast(string) c.state, cast(string) to);
  final switch (to) {
  case ClusterState.pending:
    c.terminatedAt = 0;
    break;
  case ClusterState.running:
    if (c.state == ClusterState.pending || c.state == ClusterState.restarting)
      c.startedAt = now;
    c.lastActivityAt = now;
    break;
  case ClusterState.restarting:
  case ClusterState.resizing:
  case ClusterState.terminating:
  case ClusterState.error_:
    break;
  case ClusterState.terminated:
    c.terminatedAt = now;
    break;
  }
  c.state = to;
  c.stateMessage = message;
}

/// Start a terminated (or failed) cluster: → pending → running.
void startCluster(ref Cluster c, long now) {
  transition(c, ClusterState.pending, now);
  transition(c, ClusterState.running, now);
}

/// Terminate an active (or failed) cluster: → terminating → terminated.
void terminateCluster(ref Cluster c, long now, string message = "") {
  transition(c, ClusterState.terminating, now);
  transition(c, ClusterState.terminated, now, message);
}

/// Restart a running cluster: → restarting → running.
void restartCluster(ref Cluster c, long now) {
  transition(c, ClusterState.restarting, now);
  transition(c, ClusterState.running, now);
}

/// Resize a running cluster: → resizing → running with the new size
/// (stopped clusters just get the new size).
void resizeCluster(ref Cluster c, int workers, long now) {
  if (c.state == ClusterState.running) {
    transition(c, ClusterState.resizing, now);
    c.numWorkers = workers;
    transition(c, ClusterState.running, now);
  } else if (c.state == ClusterState.terminated || c.state == ClusterState.error_)
    c.numWorkers = workers;
  else
    throw DbxException.ruleViolation("rule.clusterTransition", cast(string) c.state, cast(string) ClusterState.resizing);
}

bool canTransition(WarehouseState from, WarehouseState to) pure {
  final switch (from) {
  case WarehouseState.stopped:
    return to == WarehouseState.starting;
  case WarehouseState.starting:
    return to == WarehouseState.running || to == WarehouseState.stopping;
  case WarehouseState.running:
    return to == WarehouseState.stopping;
  case WarehouseState.stopping:
    return to == WarehouseState.stopped;
  }
}

void transition(ref SqlWarehouse w, WarehouseState to, long now) {
  if (!canTransition(w.state, to))
    throw DbxException.ruleViolation("rule.warehouseTransition", cast(string) w.state, cast(string) to);
  if (to == WarehouseState.running) {
    w.startedAt = now;
    w.lastActivityAt = now;
  } else if (to == WarehouseState.stopped)
    w.stoppedAt = now;
  w.state = to;
}

void startWarehouse(ref SqlWarehouse w, long now) {
  transition(w, WarehouseState.starting, now);
  transition(w, WarehouseState.running, now);
}

void stopWarehouse(ref SqlWarehouse w, long now) {
  transition(w, WarehouseState.stopping, now);
  transition(w, WarehouseState.stopped, now);
}

bool canTransition(WorkspaceStatus from, WorkspaceStatus to) pure {
  final switch (from) {
  case WorkspaceStatus.provisioning:
    return to == WorkspaceStatus.running || to == WorkspaceStatus.failed;
  case WorkspaceStatus.running:
    return to == WorkspaceStatus.stopped || to == WorkspaceStatus.failed;
  case WorkspaceStatus.stopped:
    return to == WorkspaceStatus.running || to == WorkspaceStatus.failed;
  case WorkspaceStatus.failed:
    return to == WorkspaceStatus.provisioning || to == WorkspaceStatus.running;
  }
}

/// Compute may only start in a running workspace.
void requireRunning(const Workspace w) {
  if (!w.isRunning)
    throw DbxException.ruleViolation("rule.workspaceNotRunning", w.id.value, cast(string) w.status);
}

///
unittest {
  Cluster c;
  c.id = ClusterId("c");
  startCluster(c, 10);
  assert(c.state == ClusterState.running && c.startedAt == 10 && c.lastActivityAt == 10);
  assert(failsWith(DbxErrorKind.ruleViolation, () { startCluster(c, 11); }), "already running");
  resizeCluster(c, 7, 12);
  assert(c.numWorkers == 7 && c.state == ClusterState.running && c.startedAt == 10);
  restartCluster(c, 13);
  assert(c.startedAt == 13);
  terminateCluster(c, 14, "idle");
  assert(c.state == ClusterState.terminated && c.terminatedAt == 14 && c.stateMessage == "idle");
  resizeCluster(c, 3, 15);
  assert(c.numWorkers == 3 && c.state == ClusterState.terminated);
  assert(failsWith(DbxErrorKind.ruleViolation, () { restartCluster(c, 16); }));

  SqlWarehouse w;
  startWarehouse(w, 20);
  assert(w.state == WarehouseState.running && w.startedAt == 20);
  stopWarehouse(w, 21);
  assert(w.state == WarehouseState.stopped && w.stoppedAt == 21);
  assert(failsWith(DbxErrorKind.ruleViolation, () { stopWarehouse(w, 22); }));

  assert(canTransition(WorkspaceStatus.running, WorkspaceStatus.stopped) && !canTransition(WorkspaceStatus.stopped,
      WorkspaceStatus.provisioning));
  Workspace ws;
  ws.status = WorkspaceStatus.stopped;
  assert(failsWith(DbxErrorKind.ruleViolation, () { requireRunning(ws); }));
}
