/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/customeridentity/test/unit/formatter.qunit",
  "uim/customeridentity/test/unit/models.qunit",
  "uim/customeridentity/test/unit/session.qunit",
  "uim/customeridentity/test/unit/dialogs.qunit",
  "uim/customeridentity/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
