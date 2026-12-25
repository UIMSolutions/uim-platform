sap.ui.define([
  "uim/agentry/controller/BaseController",
  "sap/ui/model/json/JSONModel",
  "sap/m/Table", "sap/m/Column", "sap/m/ColumnListItem", "sap/m/Text", "sap/m/ObjectIdentifier", "sap/m/ObjectStatus",
  "sap/m/OverflowToolbar", "sap/m/ToolbarSpacer", "sap/m/Title", "sap/m/SearchField", "sap/m/Button",
  "sap/m/Dialog", "sap/m/Label", "sap/m/TextArea", "sap/ui/layout/form/SimpleForm",
  "sap/m/MessageBox", "sap/m/MessageToast",
  "sap/ui/core/format/DateFormat",
  "uim/agentry/model/api", "uim/agentry/model/resources"
], function (BaseController, JSONModel, Table, Column, ColumnListItem, Text, ObjectIdentifier, ObjectStatus,
  OverflowToolbar, ToolbarSpacer, Title, SearchField, Button, Dialog, Label, TextArea, SimpleForm,
  MessageBox, MessageToast, DateFormat, api, resources) {
  "use strict";

  var SYSTEM_FIELDS = [
    { f: "id", l: "colId" }, { f: "createdAt", l: "colCreated", t: "date" }, { f: "createdBy", l: "colCreatedBy" },
    { f: "updatedAt", l: "colChanged", t: "date" }, { f: "updatedBy", l: "colChangedBy" }
  ];

  /**
   * List, create, change, delete and lifecycle actions of every resource in
   * model/resources.js. A table is created when its page is opened first.
   */
  return BaseController.extend("uim.agentry.controller.Resource", {

    onInit: function () {
      this._mTables = {};
      this._oDateFormat = DateFormat.getDateTimeInstance({ style: "short" });
      this._oNames = new JSONModel({}); // set → id → name, for references
      this.getView().setModel(this._oNames, "names");
      this.getRouter().getRoute("resource").attachPatternMatched(this._onRouteMatched, this);
    },

    _onRouteMatched: function (oEvent) {
      var oArguments = oEvent.getParameter("arguments");
      var oResource = resources.byKey(oArguments.resource);
      if (!oResource || !resources.canRead(oResource, this.getSession())) {
        this.getRouter().navTo("overview", {}, true);
        return;
      }
      if (this._oServiceModel !== this.getModel()) { // another session: other data, other authorizations
        this._oServiceModel = this.getModel();
        this._oNames.setData({});
        this._destroyTables();
      }
      if (this._oDetails) { // another object or page, e.g. by the back button
        var oOld = this._oDetails;
        this._oDetails = null;
        oOld.close();
      }
      this._show(oResource);
      if (oArguments.id) {
        this._showDetails(oResource, decodeURIComponent(oArguments.id));
      }
    },

    // ── table ───────────────────────────────────────────────────────────

    _show: function (oResource) {
      var bNew = !this._mTables[oResource.key];
      this._oResource = oResource;
      this._loadNames(oResource);
      if (bNew) {
        this._mTables[oResource.key] = this._createTable(oResource);
        this.byId("content").addItem(this._mTables[oResource.key].table);
      }
      Object.keys(this._mTables).forEach(function (k) {
        this._mTables[k].table.setVisible(k === oResource.key);
      }, this);
      if (!bNew) {
        this._refresh();
      }
    },

    _destroyTables: function () {
      Object.keys(this._mTables).forEach(function (k) { this._mTables[k].table.destroy(); }, this);
      this._mTables = {};
    },

    _createTable: function (oResource) {
      var oSession = this.getSession();
      var oState = new JSONModel({ count: 0, row: null });
      var bWrite = resources.canWrite(oResource, oSession);
      var bActions = oResource.actions.some(function (a) { return resources.canRun(a, oResource, oSession); });
      var oTable = new Table(this.createId(oResource.key + "Table"), {
        growing: true, growingThreshold: 50, growingScrollToLoad: true, sticky: ["ColumnHeaders", "HeaderToolbar"],
        mode: bWrite || bActions ? "SingleSelectLeft" : "None",
        noDataText: "{i18n>noData}",
        columns: oResource.columns.map(function (c) {
          return new Column({
            header: new Text({ text: this.getText(c.l) }),
            minScreenWidth: c.w, demandPopin: !!c.w, popinDisplay: "Inline"
          });
        }, this),
        selectionChange: function (oEvent) {
          oState.setProperty("/row", oEvent.getParameter("listItem").getBindingContext().getObject());
        }
      });
      oTable.setModel(oState, "table");
      oTable.setHeaderToolbar(this._createToolbar(oResource, oTable, bWrite));

      var sSelect = ["id"].concat(this._statusField(oResource)).filter(Boolean).join(",");
      oTable.bindItems({
        path: "/" + oResource.set,
        parameters: { $count: true, $orderby: oResource.order, $select: sSelect },
        template: new ColumnListItem({
          type: "Navigation",
          press: function (oEvent) {
            this.getRouter().navTo("resource", {
              resource: oResource.key, id: encodeURIComponent(oEvent.getSource().getBindingContext().getProperty("id"))
            });
          }.bind(this),
          cells: oResource.columns.map(this._createCell, this)
        }),
        templateShareable: false,
        events: {
          dataReceived: function (oEvent) {
            oState.setProperty("/count", oTable.getBinding("items").getLength());
            this._selectAgain(oTable, oState);
            if (oEvent.getParameter("error")) {
              this._onLoadError();
            }
          }.bind(this)
        }
      });
      return { table: oTable, state: oState };
    },

    /** Fields that decide which buttons are enabled. */
    _statusField: function (oResource) {
      return [
        oResource.actions.some(function (a) { return a.when; }) || oResource.editWhen ? "status" : "",
        oResource.locked || ""
      ];
    },

    /** Refreshing the list keeps the selected row, with its new status. */
    _selectAgain: function (oTable, oState) {
      var oItem = oTable.getSelectedItem();
      oState.setProperty("/row", oItem && oItem.getBindingContext() ? oItem.getBindingContext().getObject() : null);
    },

    /** The list was rejected: find out why (an ended session leads to the login). */
    _onLoadError: function () {
      api.get("auth/me").then(function () {
        MessageToast.show(this.getText("loadFailed"));
      }.bind(this), this.showError.bind(this));
    },

    _createToolbar: function (oResource, oTable, bWrite) {
      var that = this;
      var oToolbar = new OverflowToolbar({
        content: [
          new Title({ text: this.getText("nav_" + oResource.key) + " ({table>/count})", level: "H2" }),
          new ToolbarSpacer(),
          new SearchField({
            width: "14rem", placeholder: this.getText("filterList"),
            search: function (oEvent) {
              var sQuery = (oEvent.getParameter("query") || "").trim();
              oTable.removeSelections(true);
              oTable.getBinding("items").changeParameters({ $search: sQuery ? '"' + sQuery.replace(/["\\]/g, " ") + '"' : undefined });
            }
          })
        ]
      });
      var fnButton = function (mSettings, fnEnabled) {
        if (fnEnabled) {
          mSettings.enabled = { path: "table>/row", formatter: function (oRow) { return !!oRow && fnEnabled(oRow); } };
        }
        oToolbar.addContent(new Button(mSettings));
      };
      var fnFree = function (oRow) { return !oResource.locked || !oRow[oResource.locked]; };

      if (bWrite && oResource.create) {
        fnButton({ id: this.createId(oResource.key + "Create"), text: this.getText("create"), icon: "sap-icon://add", type: "Emphasized", press: this._create.bind(this, oResource) });
      }
      oResource.actions.forEach(function (a) {
        if (resources.canRun(a, oResource, this.getSession())) {
          fnButton({ text: this.getText(a.text), icon: a.icon, press: function () { that._onAction(oResource, a); } },
            function (oRow) { return !a.when || a.when.indexOf(oRow.status) >= 0; });
        }
      }, this);
      if (bWrite) {
        if (!oResource.noEdit) {
          fnButton({ icon: "sap-icon://edit", tooltip: this.getText("edit"), press: function () { that._edit(oResource, that._row().id); } },
            function (oRow) { return fnFree(oRow) && (!oResource.editWhen || oResource.editWhen.indexOf(oRow.status) >= 0); });
        }
        fnButton({ icon: "sap-icon://delete", tooltip: this.getText("delete"), press: this._delete.bind(this, oResource) }, fnFree);
      }
      fnButton({ icon: "sap-icon://refresh", tooltip: this.getText("refresh"), press: this._refresh.bind(this) });
      return oToolbar;
    },

    _createCell: function (c) {
      // targetType any: the formatters get the plain values, not locale formatted strings
      var part = function (sPath) { return { path: sPath, targetType: "any" }; };
      if (c.sub) {
        return new ObjectIdentifier({ title: { path: c.f, targetType: "any" }, text: { path: c.sub, targetType: "any" } });
      }
      if (c.t === "status" || c.t === "locked") {
        return new ObjectStatus({
          text: { parts: [part(c.f)], formatter: this._format.bind(this, c) },
          state: { parts: [part(c.f)], formatter: c.t === "locked" ? function (b) { return b ? "Error" : "Success"; } : this.formatter.statusState }
        });
      }
      var aParts = [part(c.f)];
      if (c.t === "list" || c.t === "scopes") {
        aParts[0].mode = "OneTime"; // the only mode in which the model hands out collections
      }
      if (c.f2) {
        aParts.push(part(c.f2));
      } else if (c.t === "ref") {
        aParts.push({ path: "names>/" + c.set });
      }
      return new Text({ text: { parts: aParts, formatter: this._format.bind(this, c) }, maxLines: 3 });
    },

    /** Display text of a value; v2 is the second field or the names of a reference. */
    _format: function (c, v, v2) {
      switch (c.t) {
        case "status":
        case "enum": return this.enumText(v);
        case "platform": return this.formatter.platformText(v);
        case "locked": return this.getText(v ? "locked" : "unlocked");
        case "bool": return this.getText(v ? "yes" : "no");
        case "date": return v ? this._oDateFormat.format(new Date(v)) : "";
        case "list": return this.formatter.join(v);
        case "scopes": return (v || []).map(function (s) { return this.getText("scope_" + s, null, true) || s; }, this).join(", ");
        case "ref": return (v && v2 && v2[v]) || v || "";
        case "sum": return String(this.formatter.sum(v, v2));
        case "bytes": return this.formatter.bytesSum(v, v2);
        case "of": return v2 ? v + " / " + v2 : "—";
        default: return v === null || v === undefined ? "" : String(v);
      }
    },

    /** Names of referenced objects, one request per set. */
    _loadNames: function (oResource) {
      var mSets = {};
      oResource.columns.concat(oResource.fields).forEach(function (c) {
        if (c.t === "ref") {
          mSets[c.set] = c.text;
        }
      });
      return Promise.all(Object.keys(mSets).map(function (sSet) {
        return api.list(sSet, "$select=id," + mSets[sSet] + "&$top=5000").then(function (aRows) {
          var m = {};
          aRows.forEach(function (r) { m[r.id] = r[mSets[sSet]]; });
          this._oNames.setProperty("/" + sSet, m);
        }.bind(this));
      }, this)).catch(function () { /* the ids are shown instead */ });
    },

    _table: function () {
      return this._mTables[this._oResource.key];
    },

    _row: function () {
      return this._table().state.getProperty("/row");
    },

    _refresh: function () {
      this._loadNames(this._oResource);
      this._table().table.getBinding("items").refresh();
    },

    // ── create, change, delete ──────────────────────────────────────────

    _fieldsOf: function (oResource) {
      var bLocal = this.getSession().localLogin;
      return oResource.fields.filter(function (f) { return bLocal || !f.localLogin; });
    },

    _create: function (oResource) {
      this.openForm({
        id: "resourceForm", title: this.getText(oResource.create), icon: oResource.icon, submit: this.getText("create"),
        fields: this._fieldsOf(oResource),
        onSubmit: function (oData) { return api.create(oResource.set, oData); }
      }).then(function (oCreated) {
        if (oCreated) {
          MessageToast.show(this.getText("created"));
          this._refresh();
        }
      }.bind(this));
    },

    _edit: function (oResource, sId) {
      return api.read(oResource.set, sId).then(function (oEntity) {
        return this.openForm({
          id: "resourceForm", title: this._titleOf(oResource, oEntity), icon: oResource.icon,
          fields: this._fieldsOf(oResource), data: oEntity,
          onSubmit: function (oChanges) {
            return Object.keys(oChanges).length ? api.update(oResource.set, sId, oChanges) : null;
          }
        });
      }.bind(this)).then(function (vResult) {
        if (vResult) {
          MessageToast.show(this.getText("saved"));
          this._refresh();
        }
      }.bind(this)).catch(this.showError.bind(this));
    },

    _titleOf: function (oResource, oEntity) {
      return this.getText("one_" + oResource.key) + (oResource.name && oEntity[oResource.name] ? ": " + oEntity[oResource.name] : "");
    },

    _delete: function (oResource) {
      var oRow = this._row();
      this._confirm(oResource.confirmDelete || "confirmDelete", "delete", function () {
        this._run(api.remove(oResource.set, oRow.id), "deleted", true);
      }.bind(this));
    },

    // ── actions ─────────────────────────────────────────────────────────

    _onAction: function (oResource, oAction) {
      var oRow = this._row();
      var fnRun = function (oMore) {
        return api.action(oAction.name, Object.assign({ id: oRow.id }, oAction.params, oMore));
      };
      var fnReport = function (oResult) {
        this._refresh();
        if (oResult && oResult.validationErrors) {
          MessageBox.warning(oResult.validationErrors);
        } else {
          MessageToast.show(this.getText("actionDone", [this.enumText((oResult && oResult.status) || "done")]));
        }
      }.bind(this);

      if (oAction.ask) {
        this.openForm({
          id: "resourceForm", title: this.getText(oAction.text), submit: this.getText(oAction.text), width: "30rem", fields: [oAction.ask],
          onSubmit: fnRun
        }).then(function (oResult) {
          if (oResult) {
            fnReport(oResult);
          }
        });
        return;
      }
      var fnStart = function () {
        // figures that are not part of the row
        var oPrepared = oAction.paramsOf ? api.read(oResource.set, oRow.id).then(oAction.paramsOf) : Promise.resolve({});
        this._run(oPrepared.then(fnRun).then(fnReport));
      }.bind(this);
      if (oAction.confirm) {
        this._confirm(oAction.confirm, oAction.text, fnStart);
      } else {
        fnStart();
      }
    },

    _confirm: function (sText, sAction, fnDo) {
      var sLabel = this.getText(sAction);
      MessageBox.confirm(this.getText(sText), {
        actions: [sLabel, MessageBox.Action.CANCEL],
        emphasizedAction: sLabel,
        onClose: function (sPressed) {
          if (sPressed === sLabel) {
            fnDo();
          }
        }
      });
    },

    _run: function (oPromise, sToast, bDeselect) {
      var oUi = this.getModel("ui");
      oUi.setProperty("/busy", true);
      oPromise.then(function () {
        if (bDeselect) {
          this._table().table.removeSelections(true);
        }
        if (sToast) {
          MessageToast.show(this.getText(sToast));
          this._refresh();
        }
      }.bind(this)).catch(function (oError) {
        this.showError(oError);
        this._refresh();
      }.bind(this)).finally(function () {
        oUi.setProperty("/busy", false);
      });
    },

    // ── details ─────────────────────────────────────────────────────────

    _showDetails: function (oResource, sId) {
      var bClient = oResource.key === "devices";
      Promise.all([
        api.read(oResource.set, sId),
        this._loadNames(oResource),
        bClient ? api.clientConfiguration(sId).catch(function () { return null; }) : null
      ]).then(function (aResults) {
        this._openDetails(oResource, aResults[0], aResults[2]);
      }.bind(this)).catch(function (oError) {
        this.showError(oError.status === 404 ? { message: this.getText("objectGone") } : oError);
        this._closeDetails(oResource);
      }.bind(this));
    },

    _openDetails: function (oResource, oEntity, oClient) {
      var mKnown = {};
      var aFields = oResource.columns.reduce(function (a, c) { // what the form does not have, e.g. the status
        return a.concat(c.t === "locked" ? [] : c.sub ? [{ f: c.f, l: c.l }] : [c]);
      }, []).concat(this._fieldsOf(oResource).map(function (f) {
        return Object.assign({}, f, { t: { select: "enum", multi: f.labels ? "scopes" : "list" }[f.t] || f.t });
      }), SYSTEM_FIELDS).filter(function (f) {
        var bShow = !mKnown[f.f] && f.t !== "password" && oEntity[f.f] !== undefined;
        mKnown[f.f] = true;
        return bShow;
      });
      var oForm = new SimpleForm({ editable: false, layout: "ResponsiveGridLayout", labelSpanXL: 4, labelSpanL: 4, labelSpanM: 4, labelSpanS: 12, adjustLabelSpan: false });
      var fnAdd = function (sLabel, sValue, bLong) {
        oForm.addContent(new Label({ text: sLabel }));
        oForm.addContent(bLong ? new TextArea({ editable: false, width: "100%", rows: 6, growing: true, growingMaxLines: 16 }).setValue(sValue)
          : new Text().setText(sValue || "—"));
      };
      aFields.forEach(function (f) {
        var v2 = f.f2 ? oEntity[f.f2] : (f.t === "ref" ? this._oNames.getProperty("/" + f.set) : undefined);
        var bLong = f.t === "area" && !!f.rows;
        fnAdd(this.getText(f.l), this._format(f, oEntity[f.f], v2), bLong);
      }, this);
      if (oClient) {
        fnAdd(this.getText("clientConfiguration"), JSON.stringify(oClient, null, 2), true);
      }

      var bEditable = resources.canWrite(oResource, this.getSession()) && oResource.create && !oResource.noEdit
        && (!oResource.editWhen || oResource.editWhen.indexOf(oEntity.status) >= 0) && !(oResource.locked && oEntity[oResource.locked]);
      var oDialog = new Dialog({
        icon: oResource.icon, contentWidth: "42rem", resizable: true, draggable: true, content: [oForm],
        buttons: [
          new Button({
            text: this.getText("edit"), type: "Emphasized", visible: !!bEditable,
            press: function () {
              oDialog.close();
              this._edit(oResource, oEntity.id);
            }.bind(this)
          }),
          new Button({ text: this.getText("close"), press: function () { oDialog.close(); } })
        ],
        afterClose: function () {
          oDialog.destroy();
          if (this._oDetails === oDialog) {
            this._oDetails = null;
            this._closeDetails(oResource);
          }
        }.bind(this)
      });
      oDialog.setTitle(this._titleOf(oResource, oEntity));
      this.getView().addDependent(oDialog);
      this._oDetails = oDialog;
      oDialog.open();
    },

    /** Back to the list, unless the user went to another page meanwhile. */
    _closeDetails: function (oResource) {
      if (this.getRouter().getHashChanger().getHash().indexOf(oResource.key + "/") === 0) {
        this.getRouter().navTo("resource", { resource: oResource.key }, true);
      }
    }
  });
});
