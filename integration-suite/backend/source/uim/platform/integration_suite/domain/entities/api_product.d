/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An API product: a bundle of API proxies offered to application
/// developers with a quota. Only published proxies may be bundled into a
/// published product.
module uim.platform.integration_suite.domain.entities.api_product;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct ApiProduct {
  mixin TenantEntity!ApiProductId;

  string name;
  string title;
  string description;
  string[] apiProxyIds;
  string[] environments; /// "sandbox", "production", …
  string[] oauthScopes;
  long quotaPerMinute; /// 0 = unlimited
  bool isPublic; /// listed in the developer portal without approval
  ApiStatus status = ApiStatus.draft;

  void validate() const {
    requireId(id.value, "apiProductId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(title, 200, "title");
    requireMaxLength(description, 4000, "description");
    foreach (p; apiProxyIds)
      requireId(p, "apiProxyIds");
    requireLabels(environments);
    requireLabels(oauthScopes);
    requireRange(quotaPerMinute, 0, 10_000_000, "quotaPerMinute");
  }
}

///
unittest {
  ApiProduct p;
  p.id = ApiProductId("sales-apis");
  p.name = "Sales APIs";
  p.apiProxyIds = ["sales-orders"];
  p.validate();
  p.quotaPerMinute = -1;
  assert(failsWith(IsuErrorKind.invalid, () { p.validate(); }));
}
