/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/servicemanager/test/unit/formatter.qunit",
  "uim/servicemanager/test/unit/models.qunit",
  "uim/servicemanager/test/unit/session.qunit",
  "uim/servicemanager/test/unit/dialogs.qunit",
  "uim/servicemanager/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
