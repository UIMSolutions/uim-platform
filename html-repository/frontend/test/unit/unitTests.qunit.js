/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/htmlrepository/test/unit/formatter.qunit",
  "uim/htmlrepository/test/unit/models.qunit",
  "uim/htmlrepository/test/unit/session.qunit",
  "uim/htmlrepository/test/unit/dialogs.qunit",
  "uim/htmlrepository/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
