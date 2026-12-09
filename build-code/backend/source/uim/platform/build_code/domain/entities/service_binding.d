/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A binding of a project to a BTP service instance (SAP HANA Cloud,
/// XSUAA, Destination, …). Instance names are unique per project.
module uim.platform.build_code.domain.entities.service_binding;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct ServiceBinding {
  mixin TenantEntity!BindingId;

  ProjectId projectId;
  ServiceKind service = ServiceKind.hana;
  string plan = "default"; /// service plan (hdi-shared, application, lite, …)
  string instanceName;
  BindingStatus status = BindingStatus.active;
  string description;

  void validate() const {
    requireId(id.value, "bindingId");
    requireId(projectId.value, "projectId");
    requireText(instanceName, "instanceName");
    if (!isValidId(instanceName))
      throw BcdException.invalid("error.invalidId", "@field.instanceName", instanceName);
    requireText(plan, "plan");
    requireMaxLength(plan, 64, "plan");
    requireMaxLength(description, 1000, "description");
  }
}

/// The usual plan of a service ("hana" → "hdi-shared").
string defaultPlan(ServiceKind kind) pure {
  final switch (kind) {
  case ServiceKind.hana:
    return "hdi-shared";
  case ServiceKind.xsuaa:
    return "application";
  case ServiceKind.destination:
  case ServiceKind.connectivity:
    return "lite";
  case ServiceKind.html5Repo:
    return "app-host";
  case ServiceKind.jobScheduler:
    return "standard";
  case ServiceKind.eventMesh:
    return "default";
  case ServiceKind.objectStore:
    return "standard";
  case ServiceKind.other:
    return "default";
  }
}

///
unittest {
  ServiceBinding b;
  b.id = BindingId("b1");
  b.projectId = ProjectId("bookshop");
  assert(failsWith(BcdErrorKind.invalid, () { b.validate(); }));
  b.instanceName = "bookshop-db";
  b.validate();
  b.instanceName = "book shop";
  assert(failsWith(BcdErrorKind.invalid, () { b.validate(); }));
  assert(defaultPlan(ServiceKind.hana) == "hdi-shared");
}
