/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require([
  "uim/snowflake/test/unit/formatter.qunit",
  "uim/snowflake/test/unit/models.qunit",
  "uim/snowflake/test/unit/session.qunit",
  "uim/snowflake/test/unit/dialogs.qunit",
  "uim/snowflake/test/unit/settings.qunit"
], function () {
  "use strict";
  QUnit.start();
});
