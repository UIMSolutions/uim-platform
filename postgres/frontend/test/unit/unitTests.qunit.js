/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/postgres/test/unit/formatter.qunit",
  "uim/postgres/test/unit/models.qunit",
  "uim/postgres/test/unit/session.qunit",
  "uim/postgres/test/unit/dialogs.qunit",
  "uim/postgres/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
