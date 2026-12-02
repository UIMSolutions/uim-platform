/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Spark cluster of a workspace: all-purpose (interactive), job or
/// pipeline compute with a fixed number of workers or autoscaling, an
/// optional auto termination after inactivity and Photon.
module uim.platform.databricks.domain.entities.cluster;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

enum int maxClusterWorkers = 1000;

struct Cluster {
  mixin TenantEntity!ClusterId;

  WorkspaceId workspaceId;
  string name;
  string description;
  ClusterType clusterType = ClusterType.interactive;
  ClusterState state = ClusterState.terminated;
  string sparkVersion = "16.4.x-scala2.12";
  string nodeType = "i3.xlarge";
  string driverNodeType; /// "" = nodeType
  int numWorkers = 2; /// fixed size (without autoscaling)
  bool autoscaleEnabled;
  int autoscaleMinWorkers = 1;
  int autoscaleMaxWorkers = 8;
  int autoTerminationMinutes = 120; /// 0 = never
  bool photonEnabled;
  string[] tags;
  string stateMessage;
  long startedAt;
  long terminatedAt;
  long lastActivityAt; /// start, job runs (auto termination counts from here)

  /// pending, running, restarting or resizing: consumes compute.
  bool isActive() const {
    return state == ClusterState.pending || state == ClusterState.running || state == ClusterState.restarting
      || state == ClusterState.resizing;
  }

  /// Workers of an active cluster (autoscaling: the minimum).
  int activeWorkers() const {
    if (!isActive)
      return 0;
    return autoscaleEnabled ? autoscaleMinWorkers : numWorkers;
  }

  /// Running without activity for longer than the auto termination.
  bool isIdleAt(long now) const {
    return state == ClusterState.running && autoTerminationMinutes > 0 && lastActivityAt > 0
      && plusSeconds(lastActivityAt, autoTerminationMinutes * 60L) < now;
  }

  void validate() const {
    requireId(id.value, "clusterId");
    requireId(workspaceId.value, "workspaceId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireText(sparkVersion, "sparkVersion");
    requireMaxLength(sparkVersion, 64, "sparkVersion");
    requireText(nodeType, "nodeType");
    requireMaxLength(nodeType, 64, "nodeType");
    requireMaxLength(driverNodeType, 64, "driverNodeType");
    requireRange(numWorkers, 0, maxClusterWorkers, "numWorkers");
    if (autoscaleEnabled) {
      requireRange(autoscaleMinWorkers, 0, maxClusterWorkers, "autoscaleMinWorkers");
      requireRange(autoscaleMaxWorkers, 1, maxClusterWorkers, "autoscaleMaxWorkers");
      if (autoscaleMinWorkers > autoscaleMaxWorkers)
        throw DbxException.ruleViolation("rule.autoscaleRange", autoscaleMinWorkers.to!string,
          autoscaleMaxWorkers.to!string);
    }
    if (autoTerminationMinutes != 0 && (autoTerminationMinutes < 10 || autoTerminationMinutes > 43_200))
      throw DbxException.ruleViolation("rule.autoTermination");
    requireMaxLength(stateMessage, 2000, "stateMessage");
    requireTags(tags);
  }
}

///
unittest {
  Cluster c;
  c.id = ClusterId("etl");
  c.workspaceId = WorkspaceId("w");
  assert(failsWith(DbxErrorKind.invalid, () { c.validate(); }), "name required");
  c.name = "ETL";
  c.validate();
  assert(!c.isActive && c.activeWorkers == 0);
  c.state = ClusterState.running;
  assert(c.activeWorkers == 2);
  c.autoscaleEnabled = true;
  c.autoscaleMinWorkers = 9;
  assert(failsWith(DbxErrorKind.ruleViolation, () { c.validate(); }));
  c.autoscaleMinWorkers = 3;
  assert(c.activeWorkers == 3);
  c.autoTerminationMinutes = 5;
  assert(failsWith(DbxErrorKind.ruleViolation, () { c.validate(); }));
  c.autoTerminationMinutes = 10;
  c.lastActivityAt = 1;
  assert(c.isIdleAt(plusSeconds(1, 601)) && !c.isIdleAt(plusSeconds(1, 599)));
}
