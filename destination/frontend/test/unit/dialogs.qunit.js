/* global QUnit */
sap.ui.define(["uim/applicationvulnerability/model/dialogs", "uim/applicationvulnerability/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("application: create compact, edit without the id", function (assert) {
    var form = Object.assign(models.emptyForms().application, { name: "Web shop", environment: "production",
      labels: "team:shop, pci" });
    var create = DIALOGS.application.payload(form);
    assert.deepEqual(create.labels, ["team:shop", "pci"]);
    assert.notOk("id" in create || "owner" in create, "empty values left to the backend");
    assert.strictEqual(DIALOGS.application.patch(form), "");
    form.edit = true;
    form.id = "web-shop";
    var edit = DIALOGS.application.payload(form);
    assert.strictEqual(DIALOGS.application.patch(form), "web-shop");
    assert.notOk("id" in edit || "edit" in edit);
    assert.strictEqual(edit.owner, "", "an empty text clears the owner");
  });

  QUnit.test("component: the package is fixed once created", function (assert) {
    var form = Object.assign(models.emptyForms().component, { id: "c1", applicationId: "web-shop", ecosystem: "maven",
      name: "org.apache.logging.log4j:log4j-core", version: "2.17.1", edit: true });
    var p = DIALOGS.component.payload(form);
    assert.strictEqual(p.version, "2.17.1");
    assert.notOk("applicationId" in p || "ecosystem" in p || "name" in p);
  });

  QUnit.test("advisory: score as number, references as list, date as timestamp", function (assert) {
    var form = Object.assign(models.emptyForms().advisory, { id: "CVE-2021-44228", title: "Log4Shell", cvssScore: "10,0",
      packageName: "log4j-core", affectedVersions: ">=2.0.0 <2.15.0", references: "https://a, https://b",
      publishedAt: new Date(2021, 11, 10) });
    var p = DIALOGS.advisory.payload(form);
    assert.strictEqual(p.cvssScore, 10);
    assert.deepEqual(p.references, ["https://a", "https://b"]);
    assert.strictEqual(p.publishedAt, "2021-12-10T23:59:59Z");
    assert.notOk("severity" in p, "empty severity: derived by the backend");
    form.edit = true;
    form.cvssScore = "";
    form.publishedAt = null;
    p = DIALOGS.advisory.payload(form);
    assert.strictEqual(p.cvssScore, 0);
    assert.strictEqual(p.publishedAt, null);
  });

  QUnit.test("import, status, finding, exception and decision", function (assert) {
    var imp = DIALOGS["import"].payload({ applicationId: "web-shop", ecosystem: "npm",
      components: "lodash@4.17.20\n# comment\n\n minimist@1.2.5 ", replace: true, scan: false });
    assert.strictEqual(DIALOGS["import"].action(), "ImportComponents");
    assert.deepEqual(imp.components, ["lodash@4.17.20", "minimist@1.2.5"]);
    assert.strictEqual(imp.replace, true);
    assert.deepEqual(DIALOGS.status.payload({ id: "f1", status: "falsePositive", note: "not reachable", number: "x" }),
      { id: "f1", status: "falsePositive", note: "not reachable" });
    var finding = DIALOGS.finding.payload({ id: "f1", assignee: "ada", note: "", dueAt: new Date(2030, 0, 31) });
    assert.strictEqual(DIALOGS.finding.patch({ id: "f1" }), "f1");
    assert.deepEqual(finding, { assignee: "ada", note: "", dueAt: "2030-01-31T23:59:59Z" });
    assert.strictEqual(DIALOGS.finding.payload({ id: "f1", dueAt: null }).dueAt, null, "no date: the SLA applies");
    var ex = DIALOGS.exception.payload({ findingId: "f1", number: "CVE · App", justification: "no fix",
      expiresAt: new Date(2030, 5, 30), edit: false });
    assert.deepEqual(ex, { findingId: "f1", justification: "no fix", expiresAt: "2030-06-30T23:59:59Z" });
    assert.strictEqual(DIALOGS.decision.action(), "DecideException");
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Remediate", description: "", edit: false }).scopes,
      ["Read", "Remediate"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
