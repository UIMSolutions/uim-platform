/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/datasphere/composer/test/unit/formatter.qunit",
  "uim/datasphere/composer/test/unit/models.qunit",
  "uim/datasphere/composer/test/unit/session.qunit",
  "uim/datasphere/composer/test/unit/dialogs.qunit",
  "uim/datasphere/composer/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
