/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/privatelink/test/unit/formatter.qunit",
  "uim/privatelink/test/unit/models.qunit",
  "uim/privatelink/test/unit/session.qunit",
  "uim/privatelink/test/unit/dialogs.qunit",
  "uim/privatelink/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
