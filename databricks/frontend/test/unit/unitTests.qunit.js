/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/databricks/test/unit/formatter.qunit",
  "uim/databricks/test/unit/models.qunit",
  "uim/databricks/test/unit/session.qunit",
  "uim/databricks/test/unit/dialogs.qunit"
], function () {
  "use strict";
  QUnit.start();
});
