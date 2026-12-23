/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/buildapps/test/unit/formatter.qunit",
  "uim/buildapps/test/unit/models.qunit",
  "uim/buildapps/test/unit/session.qunit",
  "uim/buildapps/test/unit/dialogs.qunit",
  "uim/buildapps/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
