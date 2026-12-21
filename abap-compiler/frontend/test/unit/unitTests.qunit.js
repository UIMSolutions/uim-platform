/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/abap/test/unit/formatter.qunit",
  "uim/abap/test/unit/models.qunit",
  "uim/abap/test/unit/session.qunit",
  "uim/abap/test/unit/dialogs.qunit",
  "uim/abap/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
