/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/solutionlifecycle/test/unit/formatter.qunit",
  "uim/solutionlifecycle/test/unit/models.qunit",
  "uim/solutionlifecycle/test/unit/session.qunit",
  "uim/solutionlifecycle/test/unit/dialogs.qunit",
  "uim/solutionlifecycle/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
