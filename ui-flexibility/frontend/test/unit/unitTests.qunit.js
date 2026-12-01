/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/uiflexibility/test/unit/formatter.qunit",
  "uim/uiflexibility/test/unit/models.qunit",
  "uim/uiflexibility/test/unit/session.qunit"
], function () {
  "use strict";
  QUnit.start();
});
