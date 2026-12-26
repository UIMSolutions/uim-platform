sap.ui.define([
  "uim/kyma/controller/BaseController",
  "sap/ui/core/Item",
  "sap/ui/model/Filter",
  "sap/ui/model/FilterOperator",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "sap/m/VBox",
  "sap/m/Label",
  "sap/m/Input",
  "sap/m/TextArea",
  "sap/m/Select",
  "sap/m/Switch",
  "sap/m/Dialog",
  "sap/m/Button",
  "uim/kyma/model/api",
  "uim/kyma/model/catalog"
], function (BaseController, Item, Filter, FilterOperator, MessageBox, MessageToast,
  VBox, Label, Input, TextArea, Select, Switch, Dialog, Button, api, catalog) {
  "use strict";

  /** Type (see model/catalog) whose property has the value. */
  function typeBy(sProperty, sValue) {
    return Object.keys(catalog).filter(function (sType) { return catalog[sType][sProperty] === sValue; })[0];
  }

  /** Fields of the generic create dialog; labels are i18n keys (type: text|number|textarea|switch|select|parent|list|pairs). */
  var CREATE_FIELDS = {
    Environments: [
      { name: "name", label: "field_name", required: true },
      { name: "description", label: "field_description" },
      { name: "plan", label: "field_plan", type: "select", value: "aws", options: ["aws", "azure", "gcp", "sapConvergedCloud", "trial", "free"] },
      { name: "region", label: "field_region" },
      { name: "autoScalerMax", label: "field_autoScalerMax", type: "number", value: "0" },
      { name: "administrators", label: "field_administrators", type: "list" }
    ],
    Namespaces: [
      { name: "environmentId", label: "field_environmentId", type: "parent", parentSet: "Environments", required: true },
      { name: "name", label: "field_name", required: true },
      { name: "description", label: "field_description" },
      { name: "cpuLimit", label: "field_cpuLimit" },
      { name: "memoryLimit", label: "field_memoryLimit" },
      { name: "istioInjection", label: "field_istioInjection", type: "switch", value: true },
      { name: "labels", label: "field_labels", type: "pairs" }
    ],
    Functions: [
      { name: "namespaceId", label: "field_namespaceId", type: "parent", parentSet: "Namespaces", required: true },
      { name: "name", label: "field_name", required: true },
      { name: "runtime", label: "field_runtime", type: "select", value: "nodejs20", options: ["nodejs20", "nodejs22", "python312"] },
      { name: "sourceCode", label: "field_sourceCode", type: "textarea", required: true,
        value: "module.exports = {\n  main: function (event, context) {\n    return 'Hello from Kyma';\n  }\n};" },
      { name: "dependencies", label: "field_dependencies", type: "textarea" },
      { name: "minReplicas", label: "field_minReplicas", type: "number", value: "1" },
      { name: "maxReplicas", label: "field_maxReplicas", type: "number", value: "5" },
      { name: "envVars", label: "field_envVars", type: "pairs" }
    ],
    ApiRules: [
      { name: "namespaceId", label: "field_namespaceId", type: "parent", parentSet: "Namespaces", required: true },
      { name: "name", label: "field_name", required: true },
      { name: "serviceName", label: "field_serviceName", required: true },
      { name: "servicePort", label: "field_servicePort", type: "number", value: "80" },
      { name: "host", label: "field_host" },
      { name: "rules", label: "field_rules", type: "textarea",
        value: "[{\"path\": \"/*\", \"methods\": [\"GET\"], \"accessStrategy\": \"noAuth\"}]" }
    ],
    ServiceInstances: [
      { name: "namespaceId", label: "field_namespaceId", type: "parent", parentSet: "Namespaces", required: true },
      { name: "name", label: "field_name", required: true },
      { name: "serviceOfferingName", label: "field_serviceOfferingName", required: true },
      { name: "servicePlanName", label: "field_servicePlanName", required: true },
      { name: "parametersJson", label: "field_parametersJson", type: "textarea" }
    ],
    ServiceBindings: [
      { name: "serviceInstanceId", label: "field_serviceInstanceId", type: "parent", parentSet: "ServiceInstances", required: true },
      { name: "name", label: "field_name", required: true },
      { name: "secretName", label: "field_secretName" }
    ],
    EventSubscriptions: [
      { name: "namespaceId", label: "field_namespaceId", type: "parent", parentSet: "Namespaces", required: true },
      { name: "name", label: "field_name", required: true },
      { name: "source", label: "field_source", required: true },
      { name: "eventTypes", label: "field_eventTypes", type: "list", required: true },
      { name: "sinkServiceName", label: "field_sinkServiceName" },
      { name: "sinkUrl", label: "field_sinkUrl" },
      { name: "typeEncoding", label: "field_typeEncoding", type: "select", value: "exact", options: ["exact", "prefix"] }
    ],
    Modules: [
      { name: "environmentId", label: "field_environmentId", type: "parent", parentSet: "Environments", required: true },
      { name: "moduleType", label: "field_moduleType", type: "select", value: "serverless",
        options: ["istio", "api-gateway", "btp-operator", "serverless", "eventing", "nats", "telemetry", "keda",
          "connectivity-proxy", "application-connector", "custom"] },
      { name: "name", label: "field_customModuleName" },
      { name: "channel", label: "field_channel", type: "select", value: "regular", options: ["regular", "fast"] }
    ],
    Applications: [
      { name: "environmentId", label: "field_environmentId", type: "parent", parentSet: "Environments", required: true },
      { name: "name", label: "field_name", required: true },
      { name: "description", label: "field_description" },
      { name: "registrationType", label: "field_registrationType", type: "select", value: "apiAndEvents", options: ["api", "events", "apiAndEvents"] },
      { name: "apis", label: "field_apis", type: "textarea" },
      { name: "events", label: "field_events", type: "textarea" }
    ]
  };

  return BaseController.extend("uim.kyma.controller.Main", {

    onInit: function () {
      this.getRouter().getRoute("main").attachPatternMatched(this._onRouteMatched, this);
    },

    _onRouteMatched: function (oEvent) {
      var mArguments = oEvent.getParameter("arguments") || {};
      this.getModel("ui").setProperty("/selectedTab", mArguments.tab || "overview");
      var sType = typeBy("tab", mArguments.tab);
      if (sType && mArguments["?query"] && mArguments["?query"].name) {
        this._filterTable(catalog[sType].table, mArguments["?query"].name);
      }
    },

    /** Filter a table by name and show the term in its search field. */
    _filterTable: function (sTableId, sName) {
      var oTable = this.byId(sTableId);
      oTable.getHeaderToolbar().getContent().forEach(function (oControl) {
        if (oControl.isA("sap.m.SearchField")) {
          oControl.setValue(sName);
        }
      });
      oTable.getBinding("items").filter(sName ? [new Filter({ path: "name", operator: FilterOperator.Contains, value1: sName, caseSensitive: false })] : []);
    },

    // ── Navigation & refresh ────────────────────────────────────────────

    onTabSelect: function (oEvent) {
      this.getRouter().navTo("main", { tab: oEvent.getParameter("key") }, true);
    },

    onTile: function (oEvent) {
      this.getRouter().navTo("main", { tab: oEvent.getSource().data("tab") });
    },

    onRefresh: function () {
      this.getModel().refresh();
      MessageToast.show(this.getText("refreshed"));
    },

    onEnvironmentPress: function (oEvent) {
      var sId = oEvent.getSource().getBindingContext().getProperty("id");
      this.getRouter().navTo("environment", { id: encodeURIComponent(sId) });
    },

    onSearch: function (sTableId, oEvent) {
      this._filterTable(sTableId, (oEvent.getParameter("query") || "").trim());
    },

    /** Run the reconciler (POST /Reconcile) and refresh everything. */
    onReconcile: function () {
      this.getModel("ui").setProperty("/busy", true);
      this.invokeAction("Reconcile").then(function (oResult) {
        MessageToast.show(this.getText("reconciled", [oResult.advanced, oResult.examined]));
        this.getModel().refresh();
      }.bind(this), this.showError.bind(this)).finally(function () {
        this.getModel("ui").setProperty("/busy", false);
      }.bind(this));
    },

    // ── Generic create dialog ───────────────────────────────────────────

    onCreate: function (sSet) {
      var aFields = CREATE_FIELDS[sSet].map(function (f) {
        return Object.assign({ type: "text", value: "", required: false, options: [] }, f, {
          label: this.getText(f.label),
          options: (f.options || []).map(function (o) { return { key: o }; })
        });
      }, this);
      this.getModel("ui").setProperty("/create", {
        set: sSet,
        title: this.getText("createTitle", [this.getText("type_" + typeBy("set", sSet))]),
        fields: aFields
      });
      this.openDialog("CreateDialog");
    },

    /** Factory of the create dialog: label + control bound to ui>value. */
    createField: function (sId, oContext) {
      var oField = oContext.getObject();
      var oControl;
      switch (oField.type) {
        case "select":
          oControl = new Select({ selectedKey: "{ui>value}", width: "100%",
            items: { path: "ui>options", template: new Item({ key: "{ui>key}", text: "{ui>key}" }), templateShareable: false } });
          break;
        case "parent":
          oControl = new Select({ selectedKey: "{ui>value}", width: "100%", forceSelection: true,
            items: { path: "/" + oField.parentSet, parameters: { $orderby: "name" },
              template: new Item({ key: "{id}", text: "{name}" }), templateShareable: false } });
          break;
        case "textarea":
          oControl = new TextArea({ value: "{ui>value}", width: "100%", rows: 6, growing: true });
          break;
        case "switch":
          oControl = new Switch({ state: "{ui>value}" });
          break;
        default:
          oControl = new Input({ value: "{ui>value}", type: oField.type === "number" ? "Number" : "Text" });
      }
      return new VBox(sId, {
        items: [new Label({ text: oField.label, required: oField.required, labelFor: oControl }), oControl]
      }).addStyleClass("sapUiSmallMarginBottom");
    },

    onSaveCreate: function () {
      var oDraft = this.getModel("ui").getProperty("/create");
      var oData = {};
      var aMissing = [];
      oDraft.fields.forEach(function (f) {
        var v = f.value;
        if (f.required && (v === "" || v === undefined || v === null)) {
          aMissing.push(f.label);
          return;
        }
        if (v === "" || v === undefined) {
          return;
        }
        if (f.type === "number") {
          v = parseInt(v, 10) || 0;
        } else if (f.type === "list") {
          v = String(v).split(",").map(function (s) { return s.trim(); }).filter(Boolean);
        }
        oData[f.name] = v;
      });
      if (aMissing.length) {
        MessageBox.warning(this.getText("required", [aMissing.join(", ")]));
        return;
      }
      var sType = typeBy("set", oDraft.set);
      var oContext = this.byId(catalog[sType].table).getBinding("items").create(oData);
      oContext.created().then(function () {
        MessageToast.show(this.getText("created", [this.getText("type_" + sType)]));
        this.refreshStatistics();
      }.bind(this), function (oError) {
        if (!oError.canceled) {
          this.showError(oError);
        }
      }.bind(this));
      this.onCancelCreate();
    },

    onCancelCreate: function () {
      this.byId("createDialog").close();
    },

    // ── Delete, actions, manifest ───────────────────────────────────────

    _selected: function (sTableId) {
      var oItem = this.byId(sTableId).getSelectedItem();
      if (!oItem) {
        MessageToast.show(this.getText("selectFirst"));
        return null;
      }
      return oItem.getBindingContext();
    },

    onDelete: function (sTableId) {
      var oContext = this._selected(sTableId);
      if (!oContext) {
        return;
      }
      var sName = oContext.getProperty("name");
      var sType = this.getText("type_" + typeBy("table", sTableId));
      MessageBox.confirm(this.getText("confirmDelete", [sType, sName]), {
        emphasizedAction: MessageBox.Action.OK,
        onClose: function (sAction) {
          if (sAction !== MessageBox.Action.OK) {
            return;
          }
          oContext.delete().then(function () {
            MessageToast.show(this.getText("deleted", [sType + " " + sName]));
            this.getModel().refresh();
          }.bind(this), this.showError.bind(this));
        }.bind(this)
      });
    },

    /** Unbound action with the selected id, e.g. PauseEventSubscription. */
    onAction: function (sTableId, sAction, bNeedsNamespace) {
      var oContext = this._selected(sTableId);
      if (!oContext) {
        return;
      }
      var mParameters = { id: oContext.getProperty("id") };
      var fnRun = function () {
        this.invokeAction(sAction, mParameters).then(function (oResult) {
          MessageToast.show(this.getText("actionDone", [oResult.name, this.formatter.enumText(oResult.status)]));
          this.byId(sTableId).getBinding("items").refresh();
          this.refreshStatistics();
        }.bind(this), this.showError.bind(this));
      }.bind(this);

      if (!bNeedsNamespace) {
        fnRun();
        return;
      }
      var oInput = new Input({ placeholder: this.getText("namespacePrompt") });
      var oDialog = new Dialog({
        title: this.getText("bindNamespace"),
        content: [oInput.addStyleClass("sapUiSmallMargin")],
        beginButton: new Button({ text: this.getText("ok"), type: "Emphasized", press: function () {
          mParameters.namespace = oInput.getValue().trim();
          oDialog.close();
          fnRun();
        } }),
        endButton: new Button({ text: this.getText("cancel"), press: function () { oDialog.close(); } }),
        afterClose: function () { oDialog.destroy(); }
      });
      this.getView().addDependent(oDialog);
      oDialog.open();
    },

    /** Show the Kubernetes custom resource of the selected entry (REST /manifest). */
    onManifest: function (sTableId, sTab) {
      var oContext = this._selected(sTableId);
      if (!oContext) {
        return;
      }
      api.get(catalog[typeBy("tab", sTab)].rest + "/" + encodeURIComponent(oContext.getProperty("id")) + "/manifest")
        .then(function (oManifest) {
          this.getModel("ui").setProperty("/manifest", JSON.stringify(oManifest, null, 2));
          return this.openDialog("ManifestDialog");
        }.bind(this)).catch(this.showError.bind(this));
    },

    onCloseManifest: function () {
      this.byId("manifestDialog").close();
    }
  });
});
