/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.usecases.manage.push_messages;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManagePushMessagesUseCase : ResourceUseCase!PushMessage, IManagePushMessages {
  protected IMobileApplicationRepository applications;
  protected IDeviceRepository devices;
  protected IPushGateway gateway;
  protected IAgentryEventPublisher events;

  this(IEntityRepository!PushMessage repo, IMobileApplicationRepository applications, IDeviceRepository devices,
    IPushGateway gateway, IAgentryEventPublisher events) {
    super(repo);
    this.applications = applications;
    this.devices = devices;
    this.gateway = gateway;
    this.events = events;
  }

  protected override string label() {
    return "Push message";
  }

  protected override void prepare(ref PushMessage next, const PushMessage previous, UserId by, ref string[] errors) {
    if (next.applicationId.isNull)
      errors ~= "applicationId is required";
    if (next.title.length == 0)
      errors ~= "title is required";
    if (next.scope_ == DeploymentScope.device && next.targetDeviceId.isNull)
      errors ~= "targetDeviceId is required for scope 'device'";
    if (next.scope_ == DeploymentScope.group && next.targetGroupName.length == 0)
      errors ~= "targetGroupName is required for scope 'group'";
    if (errors.length)
      return;
    if (previous.status == PushStatus.sent)
      throw new BusinessRuleException("A sent message cannot be changed");
    if (!applications.existsById(next.tenantId, next.applicationId))
      throw new BusinessRuleException("Mobile application '" ~ next.applicationId.value ~ "' does not exist");
  }

  UsecaseResult send(TenantId tenantId, string id, UserId by) {
    return guarded(() {
      auto m = get(tenantId, id);
      if (m.isNull)
        return notFound(label, id);
      if (m.status == PushStatus.sent)
        return rejected("The message was already sent", id);
      if (!gateway.isConfigured)
        return rejected("No push gateway is configured (pushGatewayUrl)", id);
      auto app = applications.findById(tenantId, m.applicationId);
      if (app.isNull || !app.pushNotificationsEnabled)
        return rejected("Push notifications are not enabled for the application", id);

      auto targets = devices.findByMobileApplication(tenantId, m.applicationId).filter!(d => d.pushToken.length
          && (d.status == DeviceStatus.active || d.status == DeviceStatus.enrolled) && (m.scope_ == DeploymentScope.tenant
            || (m.scope_ == DeploymentScope.device && d.id == m.targetDeviceId)
            || (m.scope_ == DeploymentScope.group && d.groupName == m.targetGroupName))).array;
      if (targets.length == 0)
        return rejected("No device with a push token matches the target", id);

      m.recipients = cast(int) targets.length;
      m.delivered = 0;
      m.errorMessage = "";
      foreach (d; targets) {
        auto r = gateway.push(d, m);
        if (r.accepted)
          m.delivered++;
        else
          m.errorMessage = d.deviceName ~ ": " ~ r.message;
      }
      m.status = m.delivered > 0 ? PushStatus.sent : PushStatus.failed;
      m.sentAt = nowStdTime();
      touch(m, by);
      repo.update(m);
      if (m.delivered < m.recipients)
        events.publish(AgentryTopics.pushFailed, Json.emptyObject
            .set("tenantId", tenantId.idText).set("id", id).set("error", m.errorMessage));
      return succeeded(id, "Accepted for %d of %d device(s)".format(m.delivered, m.recipients));
    });
  }
}

///
unittest {
  mixin(ShowTest!("ManagePushMessagesUseCase"));

  static class Gateway : IPushGateway {
    bool configured;
    bool isConfigured() {
      return configured;
    }

    PushResult push(const MobileDevice device, const PushMessage message) {
      return PushResult(device.id.value != "d2", "unregistered");
    }
  }

  auto t = TenantId("t1");
  auto by = UserId("op");
  auto apps = new MobileApplicationRepository();
  auto app = MobileApplication(t, MobileApplicationId("app"));
  app.pushNotificationsEnabled = true;
  apps.save(app);
  auto devices = new DeviceRepository();
  foreach (id; ["d1", "d2", "d3"]) {
    auto d = MobileDevice(t, DeviceId(id));
    d.mobileApplicationId = app.id;
    d.pushToken = id == "d3" ? "" : "token";
    devices.save(d);
  }
  auto gateway = new Gateway;
  auto uc = new ManagePushMessagesUseCase(new EntityRepository!PushMessage(), apps, devices, gateway, new NullEventPublisher);
  PushMessage m;
  m.tenantId = t;
  m.applicationId = app.id;
  m.title = "Maintenance";
  auto id = uc.create(m, by).id;
  assert(uc.send(t, id, by).code == 422 && uc.get(t, id).status == PushStatus.draft); // no gateway: nothing is pretended
  gateway.configured = true;
  assert(uc.send(t, id, by).isSuccess);
  assert(uc.get(t, id).delivered == 1 && uc.get(t, id).recipients == 2 && uc.get(t, id).status == PushStatus.sent);
  assert(uc.send(t, id, by).code == 422);
}
