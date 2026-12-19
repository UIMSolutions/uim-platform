/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An integration flow (iFlow): moves messages from a sender system over
/// processing steps (mapping, routing, enrichment, …) to a receiver system.
/// It belongs to a package and may use a message mapping. The design time
/// version is changed by the developers; deploying copies it to the runtime
/// (deployedVersion) and starts the flow. Only started flows process
/// messages.
module uim.platform.integration_suite.domain.entities.integration_flow;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

enum size_t maxFlowSteps = 50;

struct IntegrationFlow {
  mixin TenantEntity!IntegrationFlowId;

  string packageId;
  string name;
  string description;
  string version_ = "1.0.0";
  FlowDirection direction = FlowDirection.outbound;
  AdapterType senderAdapter = AdapterType.http_;
  string senderEndpoint; /// address the sender calls ("/orders") or polls
  AdapterType receiverAdapter = AdapterType.http_;
  string receiverEndpoint; /// address of the receiver system
  string mappingId; /// optional message mapping
  string[] steps; /// processing steps in order ("Content Modifier", "Message Mapping", …)
  long timeoutSeconds = 60;
  // runtime (computed)
  RuntimeStatus runtimeStatus = RuntimeStatus.notDeployed;
  string deployedVersion;
  long deployedAt; /// std time
  string deployedBy;
  string deploymentError;

  bool isStarted() const {
    return runtimeStatus == RuntimeStatus.started;
  }

  /// Is the design time ahead of the runtime (deploy again)?
  bool hasUndeployedChanges() const {
    return isStarted && deployedVersion != version_;
  }

  void validate() const {
    requireId(id.value, "flowId");
    requireId(packageId, "packageId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 4000, "description");
    normalizeVersion(version_);
    requireOptionalEndpoint(senderEndpoint, "senderEndpoint");
    requireOptionalEndpoint(receiverEndpoint, "receiverEndpoint");
    requireOptionalId(mappingId, "mappingId");
    requireRange(timeoutSeconds, 1, 3600, "timeoutSeconds");
    if (steps.length > maxFlowSteps)
      throw IsuException.invalid("error.tooManyValues", "@field.steps", maxFlowSteps.to!string);
    foreach (s; steps)
      requireMaxLength(s, 100, "steps");
  }
}

///
unittest {
  IntegrationFlow f;
  f.id = IntegrationFlowId("replicate-orders");
  f.packageId = "order-to-cash";
  f.name = "Replicate Sales Orders";
  f.senderEndpoint = "/orders";
  f.receiverEndpoint = "https://s4.example.com/sap/opu/odata/sap/API_SALES_ORDER_SRV";
  f.validate();
  assert(!f.isStarted && !f.hasUndeployedChanges);
  f.runtimeStatus = RuntimeStatus.started;
  f.deployedVersion = "1.0.0";
  f.version_ = "1.0.1";
  assert(f.hasUndeployedChanges);
  f.receiverEndpoint = "no endpoint";
  assert(failsWith(IsuErrorKind.invalid, () { f.validate(); }));
}
