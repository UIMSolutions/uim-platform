/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/eventmesh/test/unit/formatter.qunit",
  "uim/eventmesh/test/unit/models.qunit",
  "uim/eventmesh/test/unit/session.qunit",
  "uim/eventmesh/test/unit/dialogs.qunit",
  "uim/eventmesh/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
