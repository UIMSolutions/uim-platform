/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/applicationvulnerability/test/unit/formatter.qunit",
  "uim/applicationvulnerability/test/unit/models.qunit",
  "uim/applicationvulnerability/test/unit/session.qunit",
  "uim/applicationvulnerability/test/unit/dialogs.qunit",
  "uim/applicationvulnerability/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
