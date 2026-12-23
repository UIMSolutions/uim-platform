/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A private link service instance: the private connection between the
/// platform and one service resource of an IaaS provider (an Azure SQL
/// server, an AWS endpoint service, a GCP service attachment). Its private
/// endpoints and the bindings of applications reference it.
module uim.platform.private_link.domain.entities.service_instance;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

struct ServiceInstance {
  mixin TenantEntity!ServiceInstanceId;

  string name;
  string description;
  IaasProvider iaasProvider = IaasProvider.azure;
  string resourceId; /// id of the provider resource (form depends on the provider)
  ServicePlan plan = ServicePlan.standard;
  string region;
  string subaccountId; /// owning subaccount (informational)
  string[] labels;
  // state (computed from the endpoints, suspended by an operator)
  InstanceStatus status = InstanceStatus.pending;
  string statusMessage;
  bool suspended;
  PrivateEndpointId privateEndpointId; /// the endpoint the bindings use (the ready one, else the newest)

  bool isReady() const {
    return !suspended && status == InstanceStatus.ready;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireResourceId(iaasProvider, resourceId);
    requireRegion(region);
    requireMaxLength(subaccountId, 64, "subaccountId");
    requireMaxLength(statusMessage, 1000, "statusMessage");
    foreach (l; labels)
      requireMaxLength(l, 100, "labels");
  }
}

///
unittest {
  ServiceInstance i;
  i.id = ServiceInstanceId("sql");
  i.name = "Orders DB";
  i.iaasProvider = IaasProvider.azure;
  i.resourceId = "/subscriptions/1/resourceGroups/rg/providers/Microsoft.Sql/servers/orders";
  i.region = "westeurope";
  i.validate();
  assert(!i.isReady);
  i.status = InstanceStatus.ready;
  assert(i.isReady);
  i.suspended = true;
  assert(!i.isReady);
  i.iaasProvider = IaasProvider.aws;
  assert(failsWith(PrivateLinkErrorKind.invalid, () { i.validate(); }), "an Azure id is no AWS id");
}
