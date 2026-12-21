sap.ui.define([
  "uim/eventmesh/controller/ListController"
], function (ListController) {
  "use strict";

  /** The bridges that carry messages from one broker to another. */
  return ListController.extend("uim.eventmesh.controller.Bridges", {
    SET: "MeshBridges"
  });
});
