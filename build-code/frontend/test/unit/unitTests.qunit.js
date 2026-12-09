/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/buildcode/test/unit/formatter.qunit",
  "uim/buildcode/test/unit/models.qunit",
  "uim/buildcode/test/unit/session.qunit",
  "uim/buildcode/test/unit/dialogs.qunit",
  "uim/buildcode/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
