/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An app host: a service instance of the HTML5 application repository. Hosts
/// of plan app-host own applications and store their static content up to
/// their size limit; hosts of plan app-runtime only read content (application
/// routers). Operators suspend a host: its content is not served then.
module uim.platform.html_repository.domain.entities.app_host;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Default size limit of a new app host (MB), as in the SAP service.
enum long defaultHostSizeLimitMb = 100;

struct AppHost {
  mixin TenantEntity!AppHostId;

  string name;
  string description;
  AppHostPlan plan = AppHostPlan.appHost;
  long sizeLimitMb = defaultHostSizeLimitMb; /// content of all applications of the host
  string subaccountId; /// owning subaccount (informational)
  string[] labels;
  AppHostStatus status = AppHostStatus.active;
  string statusMessage;

  bool isActive() const {
    return status == AppHostStatus.active;
  }

  /// Hosts of plan app-host own applications.
  bool ownsApps() const {
    return plan == AppHostPlan.appHost;
  }

  long sizeLimitBytes() const {
    return sizeLimitMb * 1024 * 1024;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireRange(sizeLimitMb, 1, 102_400, "sizeLimitMb");
    requireMaxLength(subaccountId, 64, "subaccountId");
    requireMaxLength(statusMessage, 1000, "statusMessage");
    foreach (l; labels)
      requireMaxLength(l, 100, "labels");
  }
}

///
unittest {
  AppHost h;
  h.id = AppHostId("prod");
  h.name = "Production";
  h.validate();
  assert(h.isActive && h.ownsApps && h.sizeLimitBytes == 100L * 1024 * 1024);
  h.sizeLimitMb = 0;
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { h.validate(); }));
  h.sizeLimitMb = 10;
  h.plan = AppHostPlan.appRuntime;
  assert(!h.ownsApps);
}
