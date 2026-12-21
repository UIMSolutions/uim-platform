sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The topics of the brokers: address, schema and what may be published. */
  return ListController.extend("uim.eventmesh.controller.Topics", {
    SET: "Topics"
  });
});
