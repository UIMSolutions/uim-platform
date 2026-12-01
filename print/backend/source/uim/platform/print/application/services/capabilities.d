/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.print.application.services.capabilities;

import uim.platform.print;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const PrtPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-print";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["queueStatuses"] = texts(domainEnumValues!PrintQueueStatus);
  j["taskStatuses"] = texts(domainEnumValues!PrintTaskStatus);
  j["printerStatuses"] = texts(domainEnumValues!PrinterStatus);
  j["protocols"] = texts(domainEnumValues!PrinterProtocol);
  j["formats"] = texts(domainEnumValues!DocumentFormat);
  j["clientStatuses"] = texts(domainEnumValues!PrintClientStatus);
  j["paperFormats"] = texts(knownPaperFormats);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["maxDocumentBytes"] = policy.maxDocumentBytes;
  p["documentRetentionDays"] = policy.documentRetentionDays;
  p["clientTimeoutSeconds"] = policy.clientTimeoutSeconds;
  p["maxFetchTasks"] = policy.maxFetchTasks;
  p["logRetentionDays"] = policy.logRetentionDays;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", PrtPolicy.init);
  assert(j["taskStatuses"].length == 6 && j["scopes"].length == 5 && j["languages"].length == 2);
}
