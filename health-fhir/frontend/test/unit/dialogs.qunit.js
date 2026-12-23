/* global QUnit */
sap.ui.define(["uim/healthfhir/model/dialogs", "uim/healthfhir/model/models"], function (DIALOGS, models) {
  "use strict";

  QUnit.module("dialogs");

  QUnit.test("patient: create compact, references send only their id", function (assert) {
    var form = Object.assign(models.emptyForms().patient, { family: "Mustermann", givenNames: "Erika",
      generalPractitionerId: "beispiel", generalPractitionerName: "Dr. Beispiel", generalPractitionerPicked: "Dr. Beispiel" });
    var create = DIALOGS.patient.payload(form);
    assert.strictEqual(create.generalPractitionerId, "beispiel");
    assert.notOk("generalPractitionerName" in create || "generalPractitionerPicked" in create, "names come from the backend");
    assert.notOk("id" in create || "edit" in create || "phone" in create, "empty values are left to the backend");
    assert.strictEqual(create.active, true);
    assert.strictEqual(DIALOGS.patient.patch(form), "");
  });

  QUnit.test("records: the patient is fixed after the create, empty values clear", function (assert) {
    var form = Object.assign(models.emptyForms().observation, { id: "o1", patientId: "erika", patientName: "Erika",
      name: "Potassium", value: "", edit: true });
    var edit = DIALOGS.observation.payload(form);
    assert.strictEqual(DIALOGS.observation.patch(form), "o1");
    assert.notOk("patientId" in edit || "patientName" in edit || "id" in edit);
    assert.strictEqual(edit.value, "", "an empty value clears it");
    assert.strictEqual(edit.practitionerId, "");
    assert.strictEqual(DIALOGS.prescription.set, "MedicationRequests");
    assert.deepEqual(DIALOGS.prescription.refs, ["medication", "practitioner"]);
  });

  QUnit.test("tenant: limits as numbers, the administrator only at onboarding", function (assert) {
    var form = Object.assign(models.emptyForms().tenant, { id: "acme", name: "ACME", adminUser: "admin",
      adminPassword: "Initial-Password-1", maxPatients: "20" });
    var create = DIALOGS.tenant.payload(form);
    assert.strictEqual(create.maxPatients, 20);
    assert.notOk("maxUsers" in create, "empty: the plan's quota");
    assert.strictEqual(create.adminPassword, "Initial-Password-1");
    form.edit = true;
    form.adminPassword = "";
    form.maxPatients = "";
    var edit = DIALOGS.tenant.payload(form);
    assert.strictEqual(edit.maxPatients, 0, "cleared: back to the plan");
    assert.notOk("adminUser" in edit || "adminPassword" in edit || "id" in edit);
  });

  QUnit.test("role and user", function (assert) {
    assert.deepEqual(DIALOGS.role.payload({ id: "R", name: "R", scopes: "Read, Write", description: "", edit: false }).scopes,
      ["Read", "Write"]);
    var user = DIALOGS.user.payload({ id: "ada", displayName: "Ada", email: "", language: "de", password: "",
      roles: "Viewer", locked: false, edit: true });
    assert.notOk("password" in user, "empty password kept");
  });
});
