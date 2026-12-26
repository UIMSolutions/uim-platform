sap.ui.define([
  "uim/servicemanager/controller/BaseController",
  "uim/servicemanager/model/models",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator"
], function (BaseController, models, Filter, FilterOperator) {
  "use strict";

  /** Table → set, the property that refers to the instance, order and columns read in addition to the shown ones. */
  var CHILDREN = {
    detailBindings: { path: "/ServiceBindings", by: "instanceId", order: "name" },
    detailOperations: { path: "/Operations", by: "resourceId", order: "createdAt desc" },
    detailLabels: { path: "/Labels", by: "resourceId", order: "key" }
  };

  /** A service instance with its bindings, operations and labels. */
  return BaseController.extend("uim.servicemanager.controller.InstanceDetail", {
    onInit: function () {
      this.attachPage("instance", "instanceDetail", "info", function (tab, args) {
        this.showInstance(args.id);
      }, "instances");
    },

    showInstance: function (id) {
      if (this._instanceId === id) {
        return; // only the tab changed
      }
      this._instanceId = id;
      this.getView().bindElement({
        path: models.entityPath("ServiceInstances", id),
        parameters: { $select: "createdBy,updatedBy" },
        events: { dataReceived: function (event) {
          if (event.getParameter("error")) {
            this._instanceId = null;
            this.toast("instanceGone");
            this.getRouter().navTo("instances", {}, true);
          }
        }.bind(this) }
      });
      Object.keys(CHILDREN).forEach(function (name) {
        var child = CHILDREN[name];
        this.byId(name).bindItems({
          path: child.path, template: this.byId(name + "Item"), templateShareable: true,
          filters: [new Filter(child.by, FilterOperator.EQ, id)], parameters: { $orderby: child.order }
        });
      }.bind(this));
    },

    instance: function () {
      return this.loadEntity("ServiceInstances", this._instanceId);
    },

    onEditInstance: function () {
      this.instance().then(this.openInstanceDialog.bind(this), this.showError.bind(this));
    },

    onBind: function () {
      this.instance().then(this.openBindingDialog.bind(this), this.showError.bind(this));
    },

    onAddLabel: function () {
      this.openDialog("label", { resourceType: "serviceInstance", resourceId: this._instanceId });
    },

    /** Deprovision: refused by the backend while bindings exist. */
    onDeprovision: function () {
      var context = this.getView().getBindingContext();
      this.confirm("confirmDeprovision", [context.getProperty("name")]).then(function () {
        this.setBusy(true);
        return this.removeEntity("ServiceInstances", this._instanceId).then(function () {
          this.toast("deprovisioned", [context.getProperty("name")]);
          this._instanceId = null;
          this.getView().unbindElement();
          this.getRouter().navTo("instances", {}, true);
          this.refreshAll();
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
      }.bind(this));
    }
  });
});
