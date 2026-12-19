/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An API proxy of the API management: exposes a target endpoint under a
/// base path of the API gateway and applies policies (API key, OAuth,
/// quota, spike arrest, caching, …). Lifecycle: draft → published →
/// deprecated → retired. Base paths are unique among the proxies that are
/// not retired.
module uim.platform.integration_suite.domain.entities.api_proxy;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct ApiProxy {
  mixin TenantEntity!ApiProxyId;

  string name;
  string title;
  string description;
  string version_ = "1.0.0";
  string basePath; /// "/sales/orders/v1"
  string targetEndpoint; /// "https://s4.example.com/sap/opu/odata/…"
  string[] policies; /// PolicyType values
  string[] tags;
  ApiStatus status = ApiStatus.draft;
  long publishedAt; /// std time of the first publication

  bool isLive() const {
    return status == ApiStatus.published || status == ApiStatus.deprecated_;
  }

  void validate() const {
    requireId(id.value, "apiProxyId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(title, 200, "title");
    requireMaxLength(description, 4000, "description");
    normalizeVersion(version_);
    if (!isValidBasePath(basePath))
      throw IsuException.invalid("error.invalidBasePath", basePath);
    if (!isValidWebhookUrl(targetEndpoint))
      throw IsuException.invalid("error.invalidEndpoint", "@field.targetEndpoint", targetEndpoint);
    foreach (p; policies)
      parseDomainEnum!PolicyType(p, "policies");
    requireLabels(tags);
  }
}

///
unittest {
  ApiProxy a;
  a.id = ApiProxyId("sales-orders");
  a.name = "SalesOrders";
  a.basePath = "/sales/orders/v1";
  a.targetEndpoint = "https://s4.example.com/sap/opu/odata/sap/API_SALES_ORDER_SRV";
  a.policies = ["verifyApiKey", "quota"];
  a.validate();
  assert(!a.isLive);
  a.policies = ["magic"];
  assert(failsWith(IsuErrorKind.invalid, () { a.validate(); }));
}
