/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/agentry/test/unit/formatter.qunit",
  "uim/agentry/test/unit/models.qunit",
  "uim/agentry/test/unit/texts.qunit"
], function () {
  "use strict";
  QUnit.start();
});
