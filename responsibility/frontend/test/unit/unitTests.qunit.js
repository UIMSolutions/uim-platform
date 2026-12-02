/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/responsibility/test/unit/formatter.qunit",
  "uim/responsibility/test/unit/models.qunit",
  "uim/responsibility/test/unit/session.qunit",
  "uim/responsibility/test/unit/dialogs.qunit"
], function () {
  "use strict";
  QUnit.start();
});
