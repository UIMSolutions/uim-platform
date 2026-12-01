/* global QUnit */
sap.ui.define(["uim/print/model/dialogs", "uim/print/model/models"], function (dialogs, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("payloads", function (assert) {
    var printer = Object.assign(models.emptyForms().printer, { id: "p1", name: "Laser", supportedFormats: "pdf, zpl", port: "9100" });
    var created = dialogs.printer.payload(printer);
    assert.deepEqual(created.supportedFormats, ["pdf", "zpl"]);
    assert.strictEqual(created.port, 9100);
    assert.notOk("edit" in created);
    var edited = dialogs.printer.payload(Object.assign({}, printer, { edit: true }));
    assert.notOk("id" in edited, "the key is not patched");
    var doc = dialogs.document.payload(Object.assign(models.emptyForms().document, { id: "d", fileName: "a.pdf", description: "x", edit: true }));
    assert.deepEqual(Object.keys(doc).sort(), ["description", "expiresAt"], "immutable members are not patched");
    var job = dialogs.print.payload(Object.assign(models.emptyForms().print, { fileName: "a.txt", content: "aGVsbG8=", copies: "2" }));
    assert.strictEqual(job.copies, 2);
    assert.strictEqual(job.colorPrint, false);
    assert.strictEqual(dialogs.print.action, "SubmitPrintJob");
  });
});
