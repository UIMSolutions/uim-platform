/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.logistic_management.application.services.capabilities;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const LgmPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-logistics";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["carrierStatuses"] = texts(domainEnumValues!CarrierStatus);
  j["transportModes"] = texts(domainEnumValues!TransportMode);
  j["locationTypes"] = texts(domainEnumValues!LocationType);
  j["locationStatuses"] = texts(domainEnumValues!LocationStatus);
  j["directions"] = texts(domainEnumValues!LogisticsDirection);
  j["freightOrderStatuses"] = texts(domainEnumValues!FreightOrderStatus);
  j["shipmentStatuses"] = texts(domainEnumValues!ShipmentStatus);
  j["deliveryStatuses"] = texts(domainEnumValues!DeliveryStatus);
  j["warehouseOrderStatuses"] = texts(domainEnumValues!WarehouseOrderStatus);
  j["warehouseTaskTypes"] = texts(domainEnumValues!WarehouseTaskType);
  j["warehouseTaskStatuses"] = texts(domainEnumValues!WarehouseTaskStatus);
  j["numberRanges"] = texts(["FO-", "SH-", "DL-", "WO-", "WT-"]);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["cancelledRetentionDays"] = policy.cancelledRetentionDays;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", LgmPolicy.init);
  assert(j["transportModes"].length == 5 && j["scopes"].length == 5 && j["languages"].length == 2);
  assert(j["freightOrderStatuses"][0].get!string == "draft" && j["warehouseTaskTypes"].length == 5);
}
