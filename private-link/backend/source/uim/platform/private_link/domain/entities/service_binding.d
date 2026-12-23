/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The binding of an application to a service instance: the application gets
/// the host name, private IP address and port of the ready endpoint as
/// credentials. A revoked binding is kept until the housekeeping removes it.
module uim.platform.private_link.domain.entities.service_binding;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

struct ServiceBinding {
  mixin TenantEntity!ServiceBindingId;

  ServiceInstanceId serviceInstanceId;
  string name;
  string applicationId; /// the bound application (e.g. a Cloud Foundry app GUID)
  string description;
  // credentials (copied from the endpoint at binding time)
  PrivateEndpointId privateEndpointId;
  string hostname;
  string privateIpAddress;
  int port;
  BindingStatus status = BindingStatus.active;
  long revokedAt;

  bool isActive() const {
    return status == BindingStatus.active;
  }

  /// The credentials handed to the application (VCAP_SERVICES style).
  Json credentials() const {
    auto j = Json.emptyObject;
    j["hostname"] = hostname;
    j["privateIpAddress"] = privateIpAddress;
    j["port"] = port;
    j["serviceInstanceId"] = serviceInstanceId.value;
    j["privateEndpointId"] = privateEndpointId.value;
    return j;
  }

  void validate() const {
    requireId(serviceInstanceId.value, "serviceInstanceId");
    requireName(name);
    requireText(applicationId, "applicationId");
    requireMaxLength(applicationId, 100, "applicationId");
    requireMaxLength(description, maxDescriptionLength, "description");
  }
}

///
unittest {
  ServiceBinding b;
  b.serviceInstanceId = ServiceInstanceId("sql");
  b.name = "orders-app";
  assert(failsWith(PrivateLinkErrorKind.invalid, () { b.validate(); }), "the application is required");
  b.applicationId = "4f3c-orders";
  b.hostname = "orders.privatelink.database.windows.net";
  b.port = 1433;
  b.validate();
  assert(b.isActive && b.credentials()["port"].get!long == 1433);
}
