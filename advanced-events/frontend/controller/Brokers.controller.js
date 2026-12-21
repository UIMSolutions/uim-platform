sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The event broker services: state, region, addresses and what lives on them. */
  return ListController.extend("uim.eventmesh.controller.Brokers", {
    SET: "BrokerServices"
  });
});
