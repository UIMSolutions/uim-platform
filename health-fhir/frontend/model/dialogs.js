sap.ui.define([
  "uim/healthfhir/model/models"
], function (models) {
  "use strict";

  /** Strip empty optional values so the backend applies its defaults. */
  function compact(object) {
    var result = {};
    Object.keys(object).forEach(function (key) {
      var v = object[key];
      if (v !== "" && v !== null && v !== undefined && !(Array.isArray(v) && v.length === 0)) {
        result[key] = v;
      }
    });
    return result;
  }

  function without(object, names) {
    var result = Object.assign({}, object);
    names.forEach(function (n) { delete result[n]; });
    return result;
  }

  /** Secrets are write-only: an empty field keeps the stored value, so it is not sent. */
  var SECRETS = ["password", "adminPassword", "credentials"];

  /** Read-only members of the forms (shown, never sent): the names of references are computed by the backend. */
  var DISPLAY = ["edit", "patientName"];

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH): empty texts and lists clear
   * optional values, empty secrets keep theirs. immutable: members fixed
   * after the create (not sent on PATCH). json: members that hold a JSON
   * document (checked before saving, formatted in the dialog).
   */
  function resource(fragment, set, required, transform, immutable, json, refs) {
    return {
      fragment: fragment, set: set, required: required, json: json || [], refs: refs || [],
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, DISPLAY);
        (refs || []).forEach(function (r) {
          delete p[r + "Name"];
          delete p[r + "Picked"];
        });
        if (transform) {
          p = transform(p, !!f.edit);
        }
        SECRETS.forEach(function (name) {
          if (p[name] === "") {
            delete p[name];
          }
        });
        return f.edit ? without(p, ["id"].concat(immutable || [])) : compact(p);
      }
    };
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder. result: controller method that shows the
   * result of an action instead of the generic toast.
   */
  return {
    // patients and master data (Write for patients, Manage for the master data)
    patient: resource("PatientDialog", "Patients", ["family"], null, [], [], ["generalPractitioner", "organization"]),
    practitioner: resource("PractitionerDialog", "Practitioners", ["family"]),
    organization: resource("OrganizationDialog", "Organizations", ["name"], null, [], [], ["partOf"]),
    medication: resource("MedicationDialog", "Medications", ["name"], null, [], [], ["manufacturer"]),
    // the records of a patient (Write): the patient is fixed after the create
    encounter: resource("EncounterDialog", "Encounters", ["patientId", "status", "encounterClass"], null, ["patientId"], [],
      ["practitioner", "organization"]),
    condition: resource("ConditionDialog", "Conditions", ["patientId", "name"], null, ["patientId"], [], ["practitioner"]),
    observation: resource("ObservationDialog", "Observations", ["patientId", "name", "status"], null, ["patientId"], [],
      ["practitioner"]),
    prescription: resource("PrescriptionDialog", "MedicationRequests", ["patientId", "status", "intent"], null, ["patientId"], [],
      ["medication", "practitioner"]),
    // identity and access management (Admin)
    role: resource("RoleDialog", "Roles", ["id", "name", "scopes"], function (p) {
      p.scopes = models.list(p.scopes);
      return p;
    }),
    user: { fragment: "UserDialog", set: "Users", required: ["id"],
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var result = { displayName: f.displayName, email: f.email, language: f.language, roles: models.list(f.roles),
          locked: !!f.locked };
        if (f.password) {
          result.password = f.password;
        }
        return f.edit ? result : compact(Object.assign(result, { id: f.id, password: f.password }));
      } },
    // tenants (Admin of the provider tenant): limits empty → the plan's quota
    tenant: resource("TenantDialog", "Tenants", ["id", "name", "plan"], function (p, edit) {
      ["maxPatients", "maxRecords", "maxUsers"].forEach(function (name) {
        var n = models.number(p[name]);
        p[name] = n === undefined ? (edit ? 0 : undefined) : n;
      });
      if (edit) {
        delete p.adminUser; // only at onboarding
      }
      return p;
    }, ["adminUser"])
  };
});
