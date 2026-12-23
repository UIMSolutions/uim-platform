sap.ui.define([
  "uim/healthfhir/controller/BaseController",
  "uim/healthfhir/model/models",
  "uim/healthfhir/model/session",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, models, session, Filter, FilterOperator) {
  "use strict";

  /** Tables of the tabs: the records of the patient. */
  var TABLES = { encounters: "patientEncounters", conditions: "patientConditions", observations: "patientObservations",
    prescriptions: "patientPrescriptions" };

  /** Clinical time a new record starts with: now. */
  var NOW_FIELDS = { encounter: "startsAt", condition: "recordedAt", observation: "effectiveAt", prescription: "authoredAt" };

  /**
   * One patient: header, the records by tab (encounters, conditions,
   * observations, prescriptions), the details and the FHIR resource. New
   * records belong to this patient.
   */
  return BaseController.extend("uim.healthfhir.controller.PatientDetail", {
    onInit: function () {
      this.attachPage("patient", "patientTitle", "encounters", function (tab, args) {
        if (this._id !== args.id) {
          this._filtered = {};
          this.getModel("view").setProperty("/patient", { id: args.id, name: "" });
        }
        this._id = args.id;
        this._path = models.entityPath("Patients", args.id);
        this.getView().bindElement({
          path: this._path,
          parameters: { $select: "createdAt,createdBy,updatedAt,updatedBy,revision,identifierSystem,content" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
              this.takeOver();
            }.bind(this)
          }
        });
        this.takeOver();
        this.showTab(tab);
      }, "patients");
    },

    /** The loaded patient: shell title and the name for the record dialogs. */
    takeOver: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (p) {
        if (p && p.id === this._id) {
          this.getModel("view").setProperty("/pageTitle", p.displayName);
          this.getModel("view").setProperty("/patient", { id: p.id, name: p.displayName });
        }
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    /** Load the records of a tab on its first visit. */
    showTab: function (tab) {
      var table = TABLES[tab];
      if (table && !this._filtered[tab]) {
        this._filtered[tab] = true;
        this.filterTable(table);
      }
    },

    baseFilters: function () {
      return [new Filter("patientId", FilterOperator.EQ, this._id)];
    },

    onDetailTab: function (event) {
      this.getRouter().navTo("patient", { id: this._id, tab: event.getParameter("key") }, true);
    },

    /** New records belong to this patient and start now; the encounter is one of the patient's. */
    dialogPrefill: function (key) {
      var prefill = { patientId: this._id, patientName: this.getModel("view").getProperty("/patient/name") };
      if (NOW_FIELDS[key]) {
        prefill[NOW_FIELDS[key]] = models.now();
      }
      if (key !== "encounter") {
        this.loadEncounterChoices(this._id);
      }
      return prefill;
    },

    onEditPatient: function () {
      this.editEntity("patient", this._path);
    },

    onDeletePatient: function () {
      var name = this.getModel("view").getProperty("/patient/name") || this._id;
      this.confirm("confirmDeletePatient", [name]).then(function () {
        this.setBusy(true);
        session.remove(this.serviceUrl(), this._path, this.token()).then(function () {
          this.toast("deleted");
          this.refreshAll();
          this.getRouter().navTo("patients", {}, true);
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
      }.bind(this));
    },

    /** The patient with all records as a FHIR Bundle (Patient/{id}/$everything). */
    onDownloadRecord: function () {
      this.download(this.fhirRoot() + "/Patient/" + encodeURIComponent(this._id) + "/$everything",
        "patient-" + this._id + ".json");
    }
  });
});
