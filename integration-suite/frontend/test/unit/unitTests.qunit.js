/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/integrationsuite/test/unit/formatter.qunit",
  "uim/integrationsuite/test/unit/models.qunit",
  "uim/integrationsuite/test/unit/session.qunit",
  "uim/integrationsuite/test/unit/dialogs.qunit",
  "uim/integrationsuite/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
