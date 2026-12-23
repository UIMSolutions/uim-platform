/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A private endpoint of a service instance: a private IP address and host
/// name in the network of the platform through which the IaaS service is
/// reached without the public internet. The owner of the IaaS resource
/// approves (or rejects) the connection; afterwards it becomes ready.
module uim.platform.private_link.domain.entities.private_endpoint;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

struct PrivateEndpoint {
  mixin TenantEntity!PrivateEndpointId;

  ServiceInstanceId serviceInstanceId;
  string name;
  string description;
  string requestMessage; /// shown to the owner of the IaaS resource
  string privateIpAddress;
  string hostname;
  int port;
  // provider side (from the instance) and state
  IaasProvider iaasProvider = IaasProvider.azure;
  string region;
  string providerEndpointId;
  EndpointStatus status = EndpointStatus.pendingAcceptance;
  string statusMessage;
  long approvedAt;
  long statusChangedAt;

  bool isReady() const {
    return status == EndpointStatus.ready;
  }

  /// Address, host name and port are known (needed to approve and to bind).
  bool hasAddress() const {
    return privateIpAddress.length && hostname.length && port > 0;
  }

  void validate() const {
    requireId(serviceInstanceId.value, "serviceInstanceId");
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireMaxLength(requestMessage, 1000, "requestMessage");
    requirePrivateIp(privateIpAddress);
    requireHostname(hostname);
    requirePort(port);
    requireMaxLength(providerEndpointId, 1024, "providerEndpointId");
    requireMaxLength(statusMessage, 1000, "statusMessage");
  }
}

///
unittest {
  PrivateEndpoint e;
  e.serviceInstanceId = ServiceInstanceId("sql");
  e.name = "pe-orders";
  e.validate();
  assert(!e.hasAddress && !e.isReady);
  e.privateIpAddress = "10.0.4.12";
  e.hostname = "orders.privatelink.database.windows.net";
  e.port = 1433;
  e.validate();
  assert(e.hasAddress);
  e.privateIpAddress = "52.1.2.3";
  assert(failsWith(PrivateLinkErrorKind.invalid, () { e.validate(); }), "public addresses are refused");
}
