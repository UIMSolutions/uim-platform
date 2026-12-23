/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/analytics/test/unit/formatter.qunit",
  "uim/analytics/test/unit/models.qunit",
  "uim/analytics/test/unit/session.qunit",
  "uim/analytics/test/unit/dialogs.qunit",
  "uim/analytics/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
