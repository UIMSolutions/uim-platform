/* global QUnit */
QUnit.config.autostart = false;
sap.ui.require(["uim/kyma/test/unit/formatter.qunit", "uim/kyma/test/unit/access.qunit"], function () {
  "use strict";
  QUnit.start();
});
