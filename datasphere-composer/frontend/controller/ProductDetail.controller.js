sap.ui.define([
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "uim/datasphere/composer/controller/BaseController",
  "uim/datasphere/composer/model/models",
  "uim/datasphere/composer/model/session"
], function (Filter, FilterOperator, BaseController, models, session) {
  "use strict";

  /**
   * A data product: its schema, its source configuration (quality rank,
   * timestamp, identifier mappings, disabled rules) with the attribute
   * mappings onto the profile, and its source records (ingest, delete,
   * the attributes of the selected record). Check and run for this product.
   */
  return BaseController.extend("uim.datasphere.composer.controller.ProductDetail", {
    onInit: function () {
      this.attachPage("product", "pageProduct", "schema", function (tab, args) {
        this.getModel("view").setProperty("/navKey", "products");
        if (this._id !== args.id) {
          this._id = args.id;
          this.getModel("view").setProperty("/record", { id: "", rows: [] });
          this.applyFilters("recordsTable", [new Filter("dataProductId", FilterOperator.EQ, args.id)]);
        }
        this.load();
      });
    },

    /** The data product and its configuration (view model); the tables of mappings and records follow it. */
    load: function () {
      var view = this.getModel("view");
      var base = this.serviceUrl();
      return session.get(base + models.entityPath("Products", this._id).substring(1), this.token()).then(function (p) {
        p.schemaRows = models.schemaRows(p.schema);
        view.setProperty("/product", p);
        view.setProperty("/pageTitle", p.name);
        if (!p.configId) {
          view.setProperty("/config", { mappingCount: 0 });
          return null;
        }
        return session.get(base + models.entityPath("Configs", p.configId).substring(1), this.token()).then(function (c) {
          view.setProperty("/config", c);
          this.applyFilters("mappingsTable", [new Filter("configId", FilterOperator.EQ, c.id)]);
        }.bind(this));
      }.bind(this), function (error) {
        this.showError(error);
        this.getRouter().navTo("products", {}, true);
      }.bind(this));
    },

    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      this.load();
    },

    /** Prefill of the dialogs: a mapping belongs to the configuration of this product. */
    dialogPrefill: function (key) {
      var view = this.getModel("view");
      if (key === "mapping") {
        return { configId: view.getProperty("/product/configId") };
      }
      return {};
    },

    /** "prefix: +49", "upper" */
    transformationText: function (type, parameter) {
      var text = this.enumText(type || "none");
      return parameter ? text + ": " + parameter : text;
    },

    /** The delimiter of joined values: a space is shown as "␣". */
    delimiterText: function (value) {
      if (value === undefined || value === null || value === "") {
        return "—";
      }
      return String(value).replace(/ /g, "␣");
    },

    onEditProduct: function () {
      this.editEntity("product", models.entityPath("Products", this._id));
    },

    onOpenProvider: function () {
      this.showList("providers", {});
    },

    onIngest: function () {
      this.openIngestDialog(this._id);
    },

    onCheckProduct: function () {
      this.showCheck([this._id]);
    },

    onRunProduct: function () {
      this.openRunDialog([this._id]);
    },

    // ── source configuration ──────────────────────────────────────────────
    onCreateConfig: function () {
      this.openDialog("config", { dataProductId: this._id, name: this.getModel("view").getProperty("/product/name") });
    },

    onEditConfig: function () {
      this.editEntity("config", models.entityPath("Configs", this.getModel("view").getProperty("/product/configId")));
    },

    onDeleteConfig: function () {
      var config = this.getModel("view").getProperty("/config");
      this.confirm("confirmDeleteConfig", [config.name]).then(function () {
        this.setBusy(true);
        session.remove(this.serviceUrl(), models.entityPath("Configs", config.id), this.token()).then(function () {
          this.toast("deleted");
          this.refreshAll();
        }.bind(this), this.showError.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
      }.bind(this));
    },

    // ── records ───────────────────────────────────────────────────────────
    onRecordSelect: function (event) {
      var row = event.getParameter("listItem").getBindingContext().getObject();
      this.getModel("view").setProperty("/record", { id: row.id, externalId: row.externalId || row.id,
        rows: models.attributeRows(row.attributes) });
    }
  });
});
