/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Conversion of domain entities to OData v4 JSON payloads.
/// Requests are read with presentation.payloads (shared with REST).
module uim.platform.agentry.presentation.odata.serializers;

import core.time : Duration;
import std.datetime.systime : SysTime;
import std.datetime.timezone : UTC;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// stdTime (hnsecs) → Edm.DateTimeOffset ("2026-11-09T10:00:00Z"); 0 → null.
Json odataTime(long stdTime) {
  if (stdTime <= 0)
    return Json(null);
  auto t = SysTime(stdTime, UTC());
  t.fracSecs = Duration.zero;
  return Json(t.toISOExtString);
}

/// Entity timestamps (createdAt / updatedAt).
Json odataTime(const SysTime time) {
  return odataTime(time.stdTime);
}

/// Every entity: see presentation.entities.
Json toOData(T)(const T e) if (is(typeof(T.init.tenantId)) && is(typeof(T.init.id))) {
  return entityToPayload(e);
}

Json toOData(const AgentryStatistics s) {
  auto j = Json.emptyObject;
  j["tenantId"] = s.tenantId.idText;
  j["mobileApplications"] = cast(int) s.mobileApplications;
  j["activeApplications"] = cast(int) s.activeApplications;
  j["appDefinitions"] = cast(int) s.appDefinitions;
  j["publishedDefinitions"] = cast(int) s.publishedDefinitions;
  j["appVersions"] = cast(int) s.appVersions;
  j["publishedVersions"] = cast(int) s.publishedVersions;
  j["devices"] = cast(int) s.devices;
  j["activeDevices"] = cast(int) s.activeDevices;
  j["suspendedDevices"] = cast(int) s.suspendedDevices;
  j["syncSessions"] = cast(int) s.syncSessions;
  j["runningSyncs"] = cast(int) s.runningSyncs;
  j["failedSyncs"] = cast(int) s.failedSyncs;
  j["backendConnections"] = cast(int) s.backendConnections;
  j["connectionErrors"] = cast(int) s.connectionErrors;
  j["deployments"] = cast(int) s.deployments;
  j["runningDeployments"] = cast(int) s.runningDeployments;
  j["failedDeployments"] = cast(int) s.failedDeployments;
  j["queuedTransactions"] = cast(int) s.queuedTransactions;
  j["failedTransactions"] = cast(int) s.failedTransactions;
  j["bytesTransferred"] = s.bytesTransferred;
  j["recordsTransferred"] = s.recordsTransferred;
  j["lastSyncAt"] = odataTime(s.lastSyncAt);
  int platform(string name) {
    if (auto v = name in s.devicesByPlatform)
      return cast(int)*v;
    return 0;
  }
  j["devicesIos"] = platform("ios");
  j["devicesAndroid"] = platform("android");
  j["devicesWindows"] = platform("windows");
  j["devicesWeb"] = platform("web");
  j["devicesCross"] = platform("cross");
  return j;
}

///
unittest {
  mixin(ShowTest!("odata serializers"));

  auto model = agentryODataModel();
  auto d = MobileDevice(TenantId("t1"), DeviceId("d1"));
  d.pushToken = "secret";
  auto j = toOData(d);
  assert(j["id"].get!string == "d1");
  assert("pushToken" !in j);
  assert(j["lastSeenAt"].type == Json.Type.null_);
  // every serialized property is declared in $metadata and vice versa
  foreach (key, value; j.get!(Json[string]))
    assert(model.find("Devices").hasProperty(key), key);
  foreach (prop; model.find("Devices").properties)
    assert(prop.name in j, prop.name);
  foreach (prop; model.find("Statistics").properties)
    assert(prop.name in toOData(AgentryStatistics.init), prop.name);
  assert(odataTime(SysTime.fromISOExtString("2026-11-09T10:00:00Z").stdTime).get!string == "2026-11-09T10:00:00Z");
}
