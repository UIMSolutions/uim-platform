sap.ui.define([
  "uim/destination/controller/BaseController",
  "uim/destination/model/models"
], function (BaseController, models) {
  "use strict";

  /**
   * One destination: its configuration (secrets only as "set"), the
   * additional properties, and a preview of what the find API hands an
   * application (merged fragments, auth tokens, certificates). Edit,
   * connection check, activate / deactivate and delete need Manage.
   */
  return BaseController.extend("uim.destination.controller.DestinationDetail", {
    onInit: function () {
      this.attachPage("destination", "destinationTitle", "configuration", function (tab, args) {
        var path = models.entityPath("Destinations", args.id);
        var view = this.getModel("view");
        if (this._path !== path) {
          view.setProperty("/lookup", null);
          view.setProperty("/detailProperties", []);
        }
        this._path = path;
        this.getView().bindElement({
          path: path,
          parameters: { $select: "propertiesText,fragments,keyStoreId,trustStoreId" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
              this.updateHeader();
            }.bind(this)
          }
        });
        this.updateHeader();
        if (tab === "lookup" && !view.getProperty("/lookup") && this.getModel("session").getProperty("/canLookup")) {
          this.onRunLookup();
        }
      }, "destinations");
    },

    /** Shell title and the properties table ("name=value" lines). */
    updateHeader: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (d) {
        if (!d) {
          return;
        }
        var view = this.getModel("view");
        view.setProperty("/pageTitle", d.name);
        view.setProperty("/detailProperties", models.lines(d.propertiesText).map(function (line) {
          var i = line.indexOf("=");
          return i < 0 ? { name: line, value: "" } : { name: line.substring(0, i), value: line.substring(i + 1) };
        }));
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    current: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    onDetailTab: function (event) {
      var key = event.getParameter("key");
      var d = this.current();
      this.getRouter().navTo("destination", { id: d ? d.id : this._path.replace(/^.*\('|'\)$/g, ""), tab: key }, true);
    },

    onRefreshDetail: function () {
      this.getView().getElementBinding().refresh();
    },

    onEditDestination: function () {
      this.editEntity("destination", this._path);
    },

    onCheck: function () {
      var d = this.current();
      if (d) {
        this.checkConnection(d.id, d.name).then(this.onRefreshDetail.bind(this), function () { /* shown */ });
      }
    },

    /** The find API for this destination (its service instance, if it is one of an instance). */
    onRunLookup: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (d) {
        var parameters = { name: d.name };
        if (d.level === "serviceInstance" && d.serviceInstance) {
          parameters.serviceInstance = d.serviceInstance;
        }
        return this.invokeAction("FindDestination", parameters).then(function (r) {
          this.showLookup(r);
          if (this.getModel("view").getProperty("/tab") !== "lookup") {
            this.getRouter().navTo("destination", { id: d.id, tab: "lookup" }, true);
          }
        }.bind(this));
      }.bind(this)).catch(this.showError.bind(this));
    },

    onToggleStatus: function () {
      var d = this.current();
      if (!d) {
        return;
      }
      var status = d.status === "active" ? "inactive" : "active";
      this.setBusy(true);
      this.patchEntity("Destinations", d.id, { status: status }).then(function () {
        this.toast("statusChanged", [d.name, this.formatter.enumText.call(this, status)]);
        this.refreshAll();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.setBusy(false);
      }.bind(this));
    },

    onDeleteDestination: function () {
      var context = this.getView().getBindingContext();
      var d = this.current();
      if (!context || !d) {
        return;
      }
      this.confirm("confirmDelete", [d.name]).then(function () {
        return context.delete().then(function () {
          this.toast("deleted");
          this.getRouter().navTo("destinations", {}, true);
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    }
  });
});
