/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Workspaces (Manage). The status changes with SetWorkspaceStatus only:
/// stopping (or a failure) terminates the clusters, stops the SQL warehouses
/// and cancels the active runs of the workspace. A workspace that still
/// contains objects cannot be deleted.
module uim.platform.databricks.application.usecases.workspaces;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageWorkspacesUseCase : ResourceInteractor!(Workspace, WorkspaceId, WorkspaceInput), IManageWorkspaces {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(Workspace, WorkspaceId) store() {
    return repos.workspaces;
  }

  protected override string term() {
    return "workspace";
  }

  protected override string eventPrefix() {
    return "workspace";
  }

  protected override string[] immutableAttributes() {
    return ["status"];
  }

  protected override WorkspaceInput toInput(const Workspace e) {
    return WorkspaceInput(e.name, e.description, e.region, cast(string) e.cloudProvider, cast(string) e.tier,
      cast(string) e.status, e.url, e.storageRoot, e.credentialId);
  }

  protected override void fromInput(TenantId t, ref Workspace e, WorkspaceInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.region = i.region.strip;
    e.cloudProvider = parseDomainEnumOr!CloudProvider(i.cloudProvider, CloudProvider.aws, "cloudProvider");
    e.tier = parseDomainEnumOr!WorkspaceTier(i.tier, WorkspaceTier.premium, "tier");
    if (creating) {
      e.status = parseDomainEnumOr!WorkspaceStatus(i.status, WorkspaceStatus.running, "status");
      e.statusChangedAt = e.createdAt;
    }
    e.url = i.url.strip;
    e.storageRoot = i.storageRoot.strip;
    e.credentialId = i.credentialId.strip;
  }

  protected override void authorizeWrite(TenantId t, const Workspace e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override Json beforeRemove(TenantId t, const Workspace e, const Caller caller) {
    auto w = e.id.value;
    auto objects = repos.clusters.countByReference(t, "workspaceId", w) + repos.warehouses.countByReference(t,
      "workspaceId", w) + repos.notebooks.countByReference(t, "workspaceId", w) + repos.jobs.countByReference(t,
      "workspaceId", w) + repos.tables.countByReference(t, "workspaceId", w) + repos.dataProducts.countByReference(t,
      "workspaceId", w) + repos.experiments.countByReference(t, "workspaceId", w) + repos.models.countByReference(t,
      "workspaceId", w);
    if (objects > 0)
      throw DbxException.ruleViolation("rule.workspaceInUse", w, objects.to!string);
    return Json.emptyObject;
  }

  Workspace setStatus(TenantId t, WorkspaceId id, string status, const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!WorkspaceStatus(status, "status");
    if (e.status == to)
      return e;
    if (!canTransition(e.status, to))
      throw DbxException.ruleViolation("rule.workspaceTransition", cast(string) e.status, cast(string) to);
    auto at = now;
    Json data = Json(["from": Json(cast(string) e.status), "to": Json(cast(string) to)]);
    batch(() {
      if (to == WorkspaceStatus.stopped || to == WorkspaceStatus.failed) {
        long clusters, warehouses, runs;
        foreach (c; repos.clusters.findByReference(t, "workspaceId", id.value))
          if (c.isActive || c.state == ClusterState.error_) {
            terminateCluster(c, at, "workspace " ~ cast(string) to);
            stampUpdated(c, caller.user, at);
            repos.clusters.save(c);
            clusters++;
          }
        foreach (w; repos.warehouses.findByReference(t, "workspaceId", id.value))
          if (w.isActive) {
            if (w.state == WarehouseState.running)
              stopWarehouse(w, at);
            else {
              transition(w, WarehouseState.stopping, at);
              transition(w, WarehouseState.stopped, at);
            }
            stampUpdated(w, caller.user, at);
            repos.warehouses.save(w);
            warehouses++;
          }
        foreach (r; repos.runs.findByReference(t, "workspaceId", id.value))
          if (r.isActive) {
            transition(r, RunState.cancelled, at, "workspace " ~ cast(string) to);
            stampUpdated(r, caller.user, at);
            repos.runs.save(r);
            runs++;
          }
        data["clusters"] = clusters;
        data["warehouses"] = warehouses;
        data["runs"] = runs;
      }
      e.status = to;
      e.statusChangedAt = at;
      stampUpdated(e, caller.user, at);
      repos.workspaces.save(e);
    });
    auto event = to == WorkspaceStatus.running ? "workspace.started" : "workspace." ~ cast(string) to;
    emit(event, t, caller.user, id.value, data);
    return e;
  }
}
