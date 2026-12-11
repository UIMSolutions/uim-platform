/// What the service supports (GET /capabilities, CLI "capabilities").
module uim.platform.customer_identity.application.services.capabilities;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

Json capabilitiesJson(string storage, string securityMode, const CidPolicy policy) {
  Json texts(const string[] values) {
    auto a = Json.emptyArray;
    foreach (v; values)
      a ~= Json(v);
    return a;
  }

  Json quota(TenantPlan plan) {
    auto q = planQuota(plan);
    return Json([
      "customers": Json(q.customers), "identityProviders": Json(q.identityProviders),
      "applications": Json(q.applications)
    ]);
  }

  auto j = Json.emptyObject;
  j["service"] = "uim-customer-identity";
  j["storage"] = storage;
  j["security"] = securityMode;
  j["storages"] = texts(["memory", "file", "sqlite", "mongodb"]);
  j["languages"] = texts(supportedLanguages);
  j["customerStatuses"] = texts(domainEnumValues!CustomerStatus);
  j["registrationSources"] = texts(domainEnumValues!RegistrationSource);
  j["providerTypes"] = texts(domainEnumValues!IdentityProviderType);
  j["consentTypes"] = texts(domainEnumValues!ConsentType);
  j["legalBases"] = texts(domainEnumValues!LegalBasis);
  j["screenSetFlows"] = texts(domainEnumValues!ScreenSetFlow);
  j["passwordStrengths"] = texts(domainEnumValues!PasswordStrength);
  j["mfaMethods"] = texts(domainEnumValues!MfaMethod);
  j["customerActions"] = texts(domainEnumValues!CustomerAction);
  j["mappableAttributes"] = texts(mappableAttributes);
  j["accountScopes"] = texts(accountScopes);
  j["plans"] = texts(domainEnumValues!TenantPlan);
  j["logCategories"] = texts(domainEnumValues!LogCategory);
  j["kpis"] = texts(statisticNames);
  j["scopes"] = texts(knownScopes);
  j["builtInRoles"] = texts(builtInRoleDefinitions.map!(r => r.id).array);
  auto quotas = Json.emptyObject;
  foreach (plan; domainEnumValues!TenantPlan)
    quotas[plan] = quota(cast(TenantPlan) plan);
  j["planQuotas"] = quotas;
  auto p = Json.emptyObject;
  p["maxFailedLogins"] = policy.maxFailedLogins;
  p["lockSeconds"] = policy.lockSeconds;
  p["minPasswordLength"] = policy.minPasswordLength;
  p["logRetentionDays"] = policy.logRetentionDays;
  p["sessionRetentionDays"] = policy.sessionRetentionDays;
  p["accountExpiryWarningDays"] = policy.accountExpiryWarningDays;
  p["revealCodes"] = policy.revealCodes;
  p["providerTenant"] = policy.providerTenant;
  j["policy"] = p;
  return j;
}

///
unittest {
  auto j = capabilitiesJson("memory", "open", CidPolicy.init);
  assert(j["providerTypes"].length == 8 && j["scopes"].length == 6 && j["languages"].length == 2);
  assert(j["planQuotas"]["free"]["customers"].get!long == 1000 && j["accountScopes"].length == 4);
  assert(j["policy"]["sessionRetentionDays"].get!long == 30 && j["customerActions"].length == 19);
}
