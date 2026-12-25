/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.services.client_configuration;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ClientConfigurationService : IClientConfigurationService {
  protected IDeviceRepository devices;
  protected IAppVersionRepository versions;
  protected IDeploymentRepository deployments;
  protected IEntityRepository!TransmitConfiguration transmitConfigurations;
  protected IEntityRepository!DataTable dataTables;

  this(IDeviceRepository devices, IAppVersionRepository versions, IDeploymentRepository deployments,
    IEntityRepository!TransmitConfiguration transmitConfigurations, IEntityRepository!DataTable dataTables) {
    this.devices = devices;
    this.versions = versions;
    this.deployments = deployments;
    this.transmitConfigurations = transmitConfigurations;
    this.dataTables = dataTables;
  }

  UsecaseResult configurationOf(TenantId tenantId, DeviceId deviceId) {
    return guarded(() {
      auto device = devices.findById(tenantId, deviceId);
      if (device.isNull)
        return notFound("Device", deviceId.value);
      if (device.status == DeviceStatus.suspended || device.status == DeviceStatus.removed)
        return denied("Device '" ~ device.deviceName ~ "' is " ~ enumValue(device.status));
      auto app = device.mobileApplicationId;

      auto data = Json.emptyObject;
      data["deviceId"] = device.id.value;
      data["applicationId"] = app.value;
      data["installedVersion"] = device.appVersionInstalled;
      data["update"] = updateFor(device);

      auto transmit = Json.emptyArray;
      foreach (c; transmitConfigurations.findByTenant(tenantId).filter!(c => c.applicationId == app && c.isActive).array
        .sort!((a, b) => a.priority != b.priority ? a.priority < b.priority : a.name < b.name))
        transmit ~= Json.emptyObject.set("name", c.name).set("connectType", enumValue(c.connectType))
          .set("stayLoggedIn", c.stayLoggedIn).set("pushEnabled", c.pushEnabled)
          .set("backgroundSync", c.backgroundSync).set("compression", c.compression)
          .set("pollingIntervalSeconds", c.pollingIntervalSeconds).set("timeoutSeconds", c.timeoutSeconds)
          .set("retryCount", c.retryCount);
      data["transmitConfigurations"] = transmit;

      auto tables = Json.emptyArray;
      foreach (t; dataTables.findByTenant(tenantId).filter!(t => t.applicationId == app && t.isActive).array
        .sort!((a, b) => a.name < b.name))
        tables ~= Json.emptyObject.set("id", t.id.value).set("name", t.name).set("kind", enumValue(t.kind))
          .set("revision", t.revision).set("recordCount", t.recordCount);
      data["dataTables"] = tables;
      return succeeded(device.id.value, "Client configuration", 200, data);
    });
  }

  /// The version of the newest deployment that reaches the device, null if it is already installed.
  protected Json updateFor(const MobileDevice device) {
    auto candidates = deployments.findByMobileApplication(device.tenantId, device.mobileApplicationId)
      .filter!(d => (d.status == DeploymentStatus.deploying || d.status == DeploymentStatus.deployed)
          && (d.scope_ == DeploymentScope.tenant || (d.scope_ == DeploymentScope.device && d.targetDeviceId == device.id.value)
            || (d.scope_ == DeploymentScope.group && d.targetGroupName == device.groupName)))
      .array.sort!((a, b) => a.startedAt > b.startedAt);
    foreach (d; candidates) {
      auto v = versions.findById(device.tenantId, d.appVersionId);
      if (v.isNull || v.status != AppVersionStatus.published)
        continue;
      if (v.versionNumber == device.appVersionInstalled)
        return Json(null);
      return Json.emptyObject.set("versionId", v.id.value).set("versionNumber", v.versionNumber)
        .set("mandatory", v.isMandatoryUpdate).set("artifactUrl", v.artifactUrl).set("checksum", v.checksum);
    }
    return Json(null);
  }
}
