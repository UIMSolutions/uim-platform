/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Subscription callbacks of the SAP BTP SaaS registry (xsuaa mode). The Callback
/// scope is granted to the registry alone, see approuter/xs-security.json.
///
///   GET    /callback/v1.0/dependencies
///   PUT    /callback/v1.0/tenants/:id   subscribe (again)  → URL of the subscriber
///   DELETE /callback/v1.0/tenants/:id   unsubscribe: the tenant is suspended, its data
///                                       stays until a provider administrator deletes it
module uim.platform.kyma.presentation.http.controllers.saas_callback;

import vibe.http.router : URLRouter;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class SaasCallbackController {
  protected SecurityGate gate;
  protected KymaPorts ports;
  protected string urlSuffix;

  this(SecurityGate gate, KymaPorts ports, string urlSuffix) {
    this.gate = gate;
    this.ports = ports;
    this.urlSuffix = urlSuffix;
  }

  void registerRoutes(URLRouter router) {
    if (gate.mode != AuthMode.xsuaa)
      return;
    router.get("/callback/v1.0/dependencies", (req, res) => respond(res, () {
      gate.authenticate(req).require(callbackScope);
      writeJson(res, 200, Json.emptyArray);
    }));
    router.put("/callback/v1.0/tenants/:id", (req, res) => respond(res, () {
      gate.authenticate(req).require(callbackScope);
      auto tenant = req.params["id"];
      validateAccessId("The tenant id", tenant);
      auto subdomain = fieldString(jsonBody(req), "subscribedSubdomain");
      ports.tenantDirectory.ensure(TenantId(tenant), subdomain);
      setStatus(tenant, TenantStatus.active);
      res.writeBody("https://" ~ subdomain ~ urlSuffix, 200, "text/plain");
    }));
    router.delete_("/callback/v1.0/tenants/:id", (req, res) => respond(res, () {
      gate.authenticate(req).require(callbackScope);
      if (ports.tenantDirectory.isKnown(idOf!TenantId(req.params["id"])))
        setStatus(req.params["id"], TenantStatus.suspended);
      writeNothing(res);
    }));
  }

  protected void setStatus(string tenant, TenantStatus status) {
    auto directory = ports.tenantDirectory;
    if (!directory.isProvider(TenantId(tenant)))
      ports.tenants.setStatus(KymaCaller.system(directory.provider, UserId("saas-registry")),
        TenantEntryId(tenant), status);
  }
}
