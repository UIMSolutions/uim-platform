/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/logistics/test/unit/formatter.qunit",
  "uim/logistics/test/unit/models.qunit",
  "uim/logistics/test/unit/session.qunit",
  "uim/logistics/test/unit/dialogs.qunit"
], function () {
  "use strict";
  QUnit.start();
});
