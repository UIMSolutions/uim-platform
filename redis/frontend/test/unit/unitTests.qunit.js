/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/redis/test/unit/formatter.qunit",
  "uim/redis/test/unit/models.qunit",
  "uim/redis/test/unit/session.qunit",
  "uim/redis/test/unit/dialogs.qunit"
], function () {
  "use strict";
  QUnit.start();
});
