/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/featureflags/test/unit/formatter.qunit",
  "uim/featureflags/test/unit/models.qunit",
  "uim/featureflags/test/unit/session.qunit",
  "uim/featureflags/test/unit/dialogs.qunit",
  "uim/featureflags/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
