/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/dms/test/unit/formatter.qunit",
  "uim/dms/test/unit/models.qunit",
  "uim/dms/test/unit/session.qunit",
  "uim/dms/test/unit/dialogs.qunit",
  "uim/dms/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
