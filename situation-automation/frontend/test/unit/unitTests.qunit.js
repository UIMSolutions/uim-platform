/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/situationautomation/test/unit/formatter.qunit",
  "uim/situationautomation/test/unit/models.qunit",
  "uim/situationautomation/test/unit/session.qunit",
  "uim/situationautomation/test/unit/dialogs.qunit",
  "uim/situationautomation/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
