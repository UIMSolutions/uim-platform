/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Subscription callbacks of the SAP BTP SaaS registry (xsuaa mode only; the
/// Callback scope is granted to the registry alone, see xs-security.json):
///   GET    /callback/v1.0/dependencies
///   PUT    /callback/v1.0/tenants/:id   onboard  → URL of the subscriber
///   DELETE /callback/v1.0/tenants/:id   offboard → all data of the tenant is deleted
module uim.platform.agentry.presentation.http.controllers.saas_callback;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class SaasCallbackController {
  protected IManageTenants tenants;
  protected TenantId provider;
  protected string urlSuffix;

  /// urlSuffix: host part after the subscriber's subdomain, e.g. "-agentry.cfapps.eu10.hana.ondemand.com"
  this(IManageTenants tenants, string providerTenant, string urlSuffix) {
    this.tenants = tenants;
    this.provider = tenantIdOf(providerTenant);
    this.urlSuffix = urlSuffix;
  }

  void registerRoutes(URLRouter router) {
    router.get("/callback/v1.0/dependencies", &dependencies);
    router.put("/callback/v1.0/tenants/:id", &subscribe);
    router.delete_("/callback/v1.0/tenants/:id", &unsubscribe);
  }

  void dependencies(HTTPServerRequest req, HTTPServerResponse res) {
    if (permitted(req, res))
      res.writeJsonBody(Json.emptyArray);
  }

  void subscribe(HTTPServerRequest req, HTTPServerResponse res) {
    if (!permitted(req, res))
      return;
    Json body = Json.emptyObject;
    try
      body = req.json.type == Json.Type.object ? req.json : Json.emptyObject;
    catch (Exception)
      return writeErrorBody(res, 400, "InvalidPayload", "Request body is not valid JSON");
    auto id = req.params["id"], subdomain = body.fieldString("subscribedSubdomain");
    if (tenants.get(provider, id).isNull) { // the registry may repeat its calls
      TenantEntry e;
      e.tenantId = provider;
      e.id = TenantEntryId(id);
      e.name = subdomain.length ? subdomain : id;
      auto r = tenants.create(e, UserId("saas-registry"));
      if (!r.isSuccess)
        return writeErrorBody(res, httpStatusOf(r), "Rejected", r.message);
    }
    res.writeBody("https://" ~ subdomain ~ urlSuffix, 200, "text/plain");
  }

  void unsubscribe(HTTPServerRequest req, HTTPServerResponse res) {
    if (!permitted(req, res))
      return;
    auto r = tenants.remove(provider, req.params["id"], UserId("saas-registry"));
    if (!r.isSuccess && r.code != 404)
      return writeErrorBody(res, httpStatusOf(r), "Rejected", r.message);
    res.writeBody("", 204, "text/plain");
  }

  protected bool permitted(HTTPServerRequest req, HTTPServerResponse res) {
    if (identityOf(req).has(callbackScope))
      return true;
    writeErrorBody(res, 403, "Forbidden", "Only the SaaS registry may call this endpoint");
    return false;
  }
}
