/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A logic flow of an application: nodes and the connections between them. A node
/// may refer to other content: {"id", "type", "connection"?, "entity"?, "page"?}.
module uim.platform.build_apps.domain.entities.logic_flow;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct LogicFlow {
  mixin TenantEntity!LogicFlowId;

  ApplicationId applicationId;
  PageId pageId; /// the page it belongs to ("" = the whole application)
  string name;
  string description;
  FlowTrigger trigger = FlowTrigger.componentEvent;
  FlowStatus status = FlowStatus.active;
  string triggerConfig; /// JSON object
  string nodes; /// JSON array
  string connections; /// JSON array
  string variables; /// JSON object
  string errorHandler; /// JSON object

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    if (pageId.isNull && (trigger == FlowTrigger.pageMount || trigger == FlowTrigger.pageUnmount))
      throw BuildAppsException.invalid("error.flowPage", cast(string) trigger);
    requireJson(triggerConfig, JsonKind.object, "triggerConfig");
    requireJson(nodes, JsonKind.array, "nodes");
    requireJson(connections, JsonKind.array, "connections");
    requireJson(variables, JsonKind.object, "variables");
    requireJson(errorHandler, JsonKind.object, "errorHandler");
  }
}

///
unittest {
  LogicFlow f;
  f.name = "Load";
  f.trigger = FlowTrigger.pageMount;
  assert(failsWith(BuildAppsErrorKind.invalid, () { f.validate(); }), "needs a page");
  f.pageId = PageId("p");
  f.validate();
}
