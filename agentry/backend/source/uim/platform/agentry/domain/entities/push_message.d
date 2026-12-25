/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.push_message;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// A push notification to the devices of an application.
struct PushMessage {
  mixin TenantEntity!(PushMessageId);

  MobileApplicationId applicationId;
  string title;
  string body_;
  DeploymentScope scope_ = DeploymentScope.tenant;
  DeviceId targetDeviceId;
  string targetGroupName;
  @readOnly PushStatus status = PushStatus.draft;
  @readOnly int recipients;
  @readOnly int delivered;
  @readOnly string errorMessage;
  @readOnly long sentAt;
}
