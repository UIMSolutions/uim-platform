sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The versions of the event schemas; topics check payloads against them. */
  return ListController.extend("uim.eventmesh.controller.Schemas", {
    SET: "EventSchemas"
  });
});
