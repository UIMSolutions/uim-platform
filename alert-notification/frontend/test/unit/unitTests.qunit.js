/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/alertnotification/test/unit/formatter.qunit",
  "uim/alertnotification/test/unit/models.qunit",
  "uim/alertnotification/test/unit/session.qunit",
  "uim/alertnotification/test/unit/dialogs.qunit"
], function () {
  "use strict";
  QUnit.start();
});
