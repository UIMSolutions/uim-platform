/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/keystore/test/unit/formatter.qunit",
  "uim/keystore/test/unit/models.qunit",
  "uim/keystore/test/unit/session.qunit",
  "uim/keystore/test/unit/dialogs.qunit",
  "uim/keystore/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
