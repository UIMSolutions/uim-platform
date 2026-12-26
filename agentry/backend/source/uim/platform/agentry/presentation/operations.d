/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Read, create, change, delete and run actions on every entity set by name.
/// The OData controller and the web console share these operations, so both
/// read the same payloads and report the same errors.
module uim.platform.agentry.presentation.operations;

import uim.platform.agentry;
import uim.platform.agentry.presentation.odata.model;
import uim.platform.agentry.presentation.odata.serializers;

mixin(ShowModule!());

@safe:

/// A refused operation with its HTTP status.
class OperationError : Exception {
  int status;
  string code;

  this(int status, string code, string msg, string file = __FILE__, size_t line = __LINE__) pure nothrow {
    super(msg, file, line);
    this.status = status;
    this.code = code;
  }
}

class EntityOperations {
  protected AgentryPorts ports;
  protected ODataServiceModel model;
  protected IResourceAdapter[string] resources;

  this(AgentryPorts ports) {
    this.ports = ports;
    this.model = agentryODataModel();
    this.resources = resourceAdapters(ports);
  }

  /// The definition of an entity set; 404 if there is none.
  const(ODataEntitySetDef) setOf(string name) {
    if (!model.has(name))
      throw new OperationError(404, "NotFound", "Unknown resource '" ~ name ~ "'");
    return model.find(name);
  }

  static void require(const RequestIdentity identity, string scope_) {
    if (!identity.has(scope_))
      throw new OperationError(403, "Forbidden", "The scope " ~ scope_ ~ " is required");
  }

  // ── Reading ─────────────────────────────────────────────────────────────

  Json[] rowsOf(const ODataEntitySetDef set, TenantId t) {
    if (auto r = set.name in resources)
      return r.rows(t);
    switch (set.name) {
    case "MobileApplications":
      return ports.mobileApplications.listMobileApplications(t).map!(e => toOData(e)).array;
    case "AppDefinitions":
      return ports.appDefinitions.listDefinitions(t).map!(e => toOData(e)).array;
    case "AppVersions":
      return ports.appVersions.listAppVersions(t).map!(e => toOData(e)).array;
    case "Devices":
      return ports.devices.listDevices(t).map!(e => toOData(e)).array;
    case "SyncSessions":
      return ports.syncSessions.listSyncSessions(t).map!(e => toOData(e)).array;
    case "BackendConnections":
      return ports.backendConnections.listBackendConnections(t).map!(e => toOData(e)).array;
    case "Deployments":
      return ports.deployments.listDeployments(t).map!(e => toOData(e)).array;
    default:
      throw new OperationError(404, "NotFound", "Unknown entity set " ~ set.name);
    }
  }

  /// Returns Json(null) if not found.
  Json entityOf(const ODataEntitySetDef set, TenantId t, string key) {
    Json wrap(T)(T e) {
      return e.isNull ? Json(null) : toOData(e);
    }

    if (auto r = set.name in resources)
      return r.one(t, key);
    switch (set.name) {
    case "MobileApplications":
      return wrap(ports.mobileApplications.getMobileApplication(t, MobileApplicationId(key)));
    case "AppDefinitions":
      return wrap(ports.appDefinitions.getDefinition(t, AppDefinitionId(key)));
    case "AppVersions":
      return wrap(ports.appVersions.getAppVersion(t, AppVersionId(key)));
    case "Devices":
      return wrap(ports.devices.getDevice(t, DeviceId(key)));
    case "SyncSessions":
      return wrap(ports.syncSessions.getSyncSession(t, SyncSessionId(key)));
    case "BackendConnections":
      return wrap(ports.backendConnections.getBackendConnection(t, BackendConnectionId(key)));
    case "Deployments":
      return wrap(ports.deployments.getDeployment(t, DeploymentId(key)));
    default:
      return Json(null);
    }
  }

  Json requireEntity(const ODataEntitySetDef set, TenantId tenant, string key) {
    auto e = entityOf(set, tenant, key);
    if (e.type == Json.Type.null_)
      throw new OperationError(404, "NotFound", set.entityType ~ " '" ~ key ~ "' not found");
    return e;
  }

  Json singletonOf(const ODataEntitySetDef set, RequestIdentity identity) {
    if (set.name == "Statistics")
      return toOData(ports.statistics.statistics(identity.tenantId));
    throw new OperationError(404, "NotFound", "Unknown singleton " ~ set.name);
  }

  // ── Writing ─────────────────────────────────────────────────────────────

  Json createEntity(const ODataEntitySetDef set, RequestIdentity identity, Json body) {
    auto t = identity.tenantId;
    UsecaseResult create(TDTO)(scope UsecaseResult delegate(TDTO) @safe call) {
      TDTO dto;
      readPayload(dto, body);
      dto.tenantId = t;
      dto.createdBy = identity.userId;
      return check(call(dto));
    }

    if (auto r = set.name in resources)
      return requireEntity(set, t, check(r.create(t, identity.userId, body)).id);

    UsecaseResult result;
    switch (set.name) {
    case "MobileApplications":
      result = create!MobileApplicationDTO(d => ports.mobileApplications.createMobileApplication(d));
      break;
    case "AppDefinitions":
      result = create!AppDefinitionDTO(d => ports.appDefinitions.createDefinition(d));
      break;
    case "AppVersions":
      result = create!AppVersionDTO(d => ports.appVersions.createAppVersion(d));
      break;
    case "Devices":
      result = create!DeviceDTO(d => ports.devices.enrollDevice(d));
      break;
    case "SyncSessions":
      result = create!SyncSessionDTO(d => ports.syncSessions.createSyncSession(d));
      break;
    case "BackendConnections":
      result = create!BackendConnectionDTO(d => ports.backendConnections.createBackendConnection(d));
      break;
    case "Deployments":
      result = create!DeploymentDTO(d => ports.deployments.createDeployment(d));
      break;
    default:
      throw new OperationError(405, "MethodNotAllowed", set.name ~ " is read-only");
    }
    return requireEntity(set, t, result.id);
  }

  Json updateEntity(const ODataEntitySetDef set, RequestIdentity identity, string key, Json body) {
    auto t = identity.tenantId;
    // merge: current entity → DTO, overlay the PATCH body, update
    void merge(TDTO, TEntity)(TEntity current, scope UsecaseResult delegate(TDTO) @safe call) {
      if (current.isNull)
        throw new OperationError(404, "NotFound", set.entityType ~ " '" ~ key ~ "' not found");
      auto dto = TDTO.fromEntity(current);
      readPayload(dto, body);
      dto.tenantId = t;
      dto.updatedBy = identity.userId;
      check(call(dto));
    }

    if (auto r = set.name in resources) {
      check(r.update(t, key, identity.userId, body));
      return requireEntity(set, t, key);
    }
    switch (set.name) {
    case "MobileApplications":
      merge!MobileApplicationDTO(ports.mobileApplications.getMobileApplication(t, MobileApplicationId(key)), (d) {
        d.applicationId = MobileApplicationId(key);
        return ports.mobileApplications.updateMobileApplication(d);
      });
      break;
    case "AppDefinitions":
      merge!AppDefinitionDTO(ports.appDefinitions.getDefinition(t, AppDefinitionId(key)), (d) {
        d.definitionId = AppDefinitionId(key);
        return ports.appDefinitions.updateDefinition(d);
      });
      break;
    case "AppVersions":
      merge!AppVersionDTO(ports.appVersions.getAppVersion(t, AppVersionId(key)), (d) {
        d.versionId = AppVersionId(key);
        return ports.appVersions.updateAppVersion(d);
      });
      break;
    case "Devices":
      merge!DeviceDTO(ports.devices.getDevice(t, DeviceId(key)), (d) {
        d.deviceId = DeviceId(key);
        return ports.devices.updateDevice(d);
      });
      break;
    case "SyncSessions":
      merge!SyncSessionDTO(ports.syncSessions.getSyncSession(t, SyncSessionId(key)), (d) {
        d.sessionId = SyncSessionId(key);
        return ports.syncSessions.updateSyncSession(d);
      });
      break;
    case "BackendConnections":
      merge!BackendConnectionDTO(ports.backendConnections.getBackendConnection(t, BackendConnectionId(key)), (d) {
        d.connectionId = BackendConnectionId(key);
        return ports.backendConnections.updateBackendConnection(d);
      });
      break;
    case "Deployments":
      merge!DeploymentDTO(ports.deployments.getDeployment(t, DeploymentId(key)), (d) {
        d.deploymentId = DeploymentId(key);
        return ports.deployments.updateDeployment(d);
      });
      break;
    default:
      throw new OperationError(405, "MethodNotAllowed", set.name ~ " is not updatable");
    }
    return requireEntity(set, t, key);
  }

  void deleteEntity(const ODataEntitySetDef set, RequestIdentity identity, string key) {
    auto t = identity.tenantId;
    if (auto r = set.name in resources) {
      check(r.remove(t, key, identity.userId));
      return;
    }
    switch (set.name) {
    case "MobileApplications":
      check(ports.mobileApplications.deleteMobileApplication(t, MobileApplicationId(key)));
      return;
    case "AppDefinitions":
      check(ports.appDefinitions.deleteDefinition(t, AppDefinitionId(key)));
      return;
    case "AppVersions":
      check(ports.appVersions.deleteAppVersion(t, AppVersionId(key)));
      return;
    case "Devices":
      check(ports.devices.removeDevice(t, DeviceId(key)));
      return;
    case "SyncSessions":
      check(ports.syncSessions.deleteSyncSession(t, SyncSessionId(key)));
      return;
    case "BackendConnections":
      check(ports.backendConnections.deleteBackendConnection(t, BackendConnectionId(key)));
      return;
    case "Deployments":
      check(ports.deployments.deleteDeployment(t, DeploymentId(key)));
      return;
    default:
      throw new OperationError(405, "MethodNotAllowed", set.name ~ " is not deletable");
    }
  }

  // ── Actions ─────────────────────────────────────────────────────────────

  /// Run an unbound action and return the affected entity (OData JSON).
  Json invokeAction(string name, RequestIdentity identity, Json body) {
    auto t = identity.tenantId;
    auto by = identity.userId;
    string id;
    readString(body, "id", id);
    if (id.length == 0)
      throw new OperationError(400, "InvalidPayload", name ~ ": parameter 'id' is required");

    string text(string key) {
      string v;
      readString(body, key, v);
      return v;
    }

    long number(string key) {
      long v;
      readLong(body, key, v);
      return v;
    }

    E status(E)() {
      E value;
      if (!tryParseEnum!E(text("status"), value))
        throw new OperationError(400, "InvalidPayload", "status must be one of " ~ enumValues!E().join(", "));
      return value;
    }

    UsecaseResult r;
    string set;
    switch (name) {
    case "SetMobileApplicationStatus":
      r = ports.mobileApplications.setMobileApplicationStatus(t, MobileApplicationId(id), status!AppStatus, by);
      set = "MobileApplications";
      break;
    case "ValidateAppDefinition":
      r = ports.appDefinitions.validateDefinition(t, AppDefinitionId(id));
      set = "AppDefinitions";
      break;
    case "PublishAppDefinition":
      r = ports.appDefinitions.publishDefinition(t, AppDefinitionId(id), by);
      set = "AppDefinitions";
      break;
    case "ArchiveAppDefinition":
      r = ports.appDefinitions.archiveDefinition(t, AppDefinitionId(id), by);
      set = "AppDefinitions";
      break;
    case "PublishAppVersion":
      r = ports.appVersions.publishAppVersion(t, AppVersionId(id), by);
      set = "AppVersions";
      break;
    case "WithdrawAppVersion":
      r = ports.appVersions.withdrawAppVersion(t, AppVersionId(id), by);
      set = "AppVersions";
      break;
    case "SetDeviceStatus":
      r = ports.devices.setDeviceStatus(t, DeviceId(id), status!DeviceStatus, by);
      set = "Devices";
      break;
    case "StartSyncSession":
      r = ports.syncSessions.startSyncSession(t, SyncSessionId(id));
      set = "SyncSessions";
      break;
    case "CompleteSyncSession":
      SyncMetricsDTO metrics;
      readPayload(metrics, body);
      r = ports.syncSessions.completeSyncSession(t, SyncSessionId(id), metrics);
      set = "SyncSessions";
      break;
    case "FailSyncSession":
      r = ports.syncSessions.failSyncSession(t, SyncSessionId(id), text("errorMessage"));
      set = "SyncSessions";
      break;
    case "CancelSyncSession":
      r = ports.syncSessions.cancelSyncSession(t, SyncSessionId(id));
      set = "SyncSessions";
      break;
    case "TestBackendConnection":
      r = ports.backendConnections.testBackendConnection(t, BackendConnectionId(id), by);
      set = "BackendConnections";
      break;
    case "StartDeployment":
      r = ports.deployments.startDeployment(t, DeploymentId(id), by);
      set = "Deployments";
      break;
    case "CompleteDeployment":
      r = ports.deployments.completeDeployment(t, DeploymentId(id), number("devicesSucceeded"), number("devicesFailed"));
      set = "Deployments";
      break;
    case "RollbackDeployment":
      r = ports.deployments.rollbackDeployment(t, DeploymentId(id), by);
      set = "Deployments";
      break;
    case "GenerateAppDefinition":
      r = ports.metadataObjects.generateDefinition(t, AppDefinitionId(id), by);
      set = "AppDefinitions";
      break;
    case "ApplyTransaction":
      r = ports.clientTransactions.apply(t, id, by);
      set = "ClientTransactions";
      break;
    case "FailTransaction":
      r = ports.clientTransactions.fail(t, id, text("errorMessage"), by);
      set = "ClientTransactions";
      break;
    case "RetryTransaction":
      r = ports.clientTransactions.retry(t, id, by);
      set = "ClientTransactions";
      break;
    case "DiscardTransaction":
      r = ports.clientTransactions.discard(t, id, by);
      set = "ClientTransactions";
      break;
    case "SendPushMessage":
      r = ports.pushMessages.send(t, id, by);
      set = "PushMessages";
      break;
    default:
      throw new OperationError(404, "NotFound", "Unknown action " ~ name);
    }
    check(r);
    return requireEntity(model.find(set), t, id);
  }

  /// Map a failed use case result to an OData error.
  UsecaseResult check(UsecaseResult result) {
    if (result.isSuccess)
      return result;
    auto status = httpStatusOf(result);
    auto code = status == 403 ? "Forbidden" : status == 404 ? "NotFound" : status == 409 ? "Conflict"
      : status == 422 ? "BusinessRuleViolation" : "BadRequest";
    throw new OperationError(status, code, result.message.length > 0 ? result.message : "Request failed");
  }
}
