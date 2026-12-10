/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/destination/test/unit/formatter.qunit",
  "uim/destination/test/unit/models.qunit",
  "uim/destination/test/unit/session.qunit",
  "uim/destination/test/unit/dialogs.qunit",
  "uim/destination/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
