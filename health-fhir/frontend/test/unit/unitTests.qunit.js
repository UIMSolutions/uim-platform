/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/healthfhir/test/unit/formatter.qunit",
  "uim/healthfhir/test/unit/models.qunit",
  "uim/healthfhir/test/unit/session.qunit",
  "uim/healthfhir/test/unit/dialogs.qunit",
  "uim/healthfhir/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
