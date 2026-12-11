/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/automationpilot/test/unit/formatter.qunit",
  "uim/automationpilot/test/unit/models.qunit",
  "uim/automationpilot/test/unit/session.qunit",
  "uim/automationpilot/test/unit/dialogs.qunit",
  "uim/automationpilot/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
