/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Clusters. Maintaining them (cluster policies: size, node types, auto
/// termination) needs Manage. Starting, terminating, restarting and
/// resizing: the creator with Develop, everybody else Operate. Compute
/// starts only in a running workspace. An active cluster or one still used
/// by jobs cannot be deleted.
module uim.platform.databricks.application.usecases.clusters;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageClustersUseCase : WorkspaceResourceInteractor!(Cluster, ClusterId, ClusterInput), IManageClusters {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(Cluster, ClusterId) store() {
    return repos.clusters;
  }

  protected override string term() {
    return "cluster";
  }

  protected override string eventPrefix() {
    return "cluster";
  }

  protected override ClusterInput toInput(const Cluster e) {
    return ClusterInput(e.workspaceId.value, e.name, e.description, cast(string) e.clusterType, e.sparkVersion,
      e.nodeType, e.driverNodeType, e.numWorkers, e.autoscaleEnabled, e.autoscaleMinWorkers, e.autoscaleMaxWorkers,
      e.autoTerminationMinutes, e.photonEnabled, e.tags.dup);
  }

  protected override void fromInput(TenantId t, ref Cluster e, ClusterInput i, bool creating, const Caller caller) {
    e.workspaceId = workspaceOf(t, i.workspaceId).id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.clusterType = parseDomainEnumOr!ClusterType(i.clusterType, ClusterType.interactive, "clusterType");
    e.sparkVersion = i.sparkVersion.strip;
    e.nodeType = i.nodeType.strip;
    e.driverNodeType = i.driverNodeType.strip;
    e.numWorkers = i.numWorkers;
    e.autoscaleEnabled = i.autoscaleEnabled;
    e.autoscaleMinWorkers = i.autoscaleMinWorkers;
    e.autoscaleMaxWorkers = i.autoscaleMaxWorkers;
    e.autoTerminationMinutes = i.autoTerminationMinutes;
    e.photonEnabled = i.photonEnabled;
    e.tags = cleanList(i.tags);
  }

  protected override void authorizeWrite(TenantId t, const Cluster e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override Json beforeRemove(TenantId t, const Cluster e, const Caller caller) {
    if (e.isActive)
      throw DbxException.ruleViolation("rule.clusterActive", e.id.value, cast(string) e.state);
    auto jobs = repos.jobs.countByReference(t, "clusterId", e.id.value);
    if (jobs > 0)
      throw DbxException.ruleViolation("rule.clusterInUse", e.id.value, jobs.to!string);
    return Json.emptyObject;
  }

  Cluster start(TenantId t, ClusterId id, const Caller caller) {
    auto c = get(t, id, caller);
    caller.requireOwnerOr(c.createdBy, developScope, operateScope);
    requireRunning(workspaceOf(t, c.workspaceId.value));
    startCluster(c, now);
    return saved(t, c, "cluster.started", caller);
  }

  Cluster terminate(TenantId t, ClusterId id, const Caller caller) {
    auto c = get(t, id, caller);
    caller.requireOwnerOr(c.createdBy, developScope, operateScope);
    terminateCluster(c, now, "terminated by " ~ caller.user.value);
    return saved(t, c, "cluster.terminated", caller);
  }

  Cluster restart(TenantId t, ClusterId id, const Caller caller) {
    auto c = get(t, id, caller);
    caller.requireOwnerOr(c.createdBy, developScope, operateScope);
    requireRunning(workspaceOf(t, c.workspaceId.value));
    restartCluster(c, now);
    return saved(t, c, "cluster.restarted", caller);
  }

  Cluster resize(TenantId t, ClusterId id, int numWorkers, const Caller caller) {
    auto c = get(t, id, caller);
    caller.requireOwnerOr(c.createdBy, developScope, operateScope);
    requireRange(numWorkers, 0, maxClusterWorkers, "numWorkers");
    auto from = c.numWorkers;
    resizeCluster(c, numWorkers, now);
    c.autoscaleEnabled = false;
    c.validate();
    return saved(t, c, "cluster.resized", caller, Json(["from": Json(from), "to": Json(numWorkers)]));
  }

  protected Cluster saved(TenantId t, Cluster c, string event, const Caller caller, Json data = Json.emptyObject) {
    stampUpdated(c, caller.user, now);
    repos.clusters.save(c);
    data["state"] = cast(string) c.state;
    emit(event, t, caller.user, c.id.value, data);
    return c;
  }
}
