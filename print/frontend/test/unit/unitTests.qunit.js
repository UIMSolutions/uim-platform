/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/print/test/unit/formatter.qunit",
  "uim/print/test/unit/models.qunit",
  "uim/print/test/unit/session.qunit",
  "uim/print/test/unit/dialogs.qunit"
], function () {
  "use strict";
  QUnit.start();
});
