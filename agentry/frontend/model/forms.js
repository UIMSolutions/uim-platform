sap.ui.define([
  "sap/m/Dialog", "sap/m/Button", "sap/m/Label", "sap/m/Input", "sap/m/TextArea", "sap/m/Select", "sap/m/MultiComboBox",
  "sap/m/Switch", "sap/m/Text", "sap/m/MessageStrip", "sap/ui/core/Item", "sap/ui/layout/form/SimpleForm",
  "sap/ui/model/json/JSONModel", "sap/ui/base/ManagedObject"
], function (Dialog, Button, Label, Input, TextArea, Select, MultiComboBox, Switch, Text, MessageStrip, Item, SimpleForm, JSONModel,
  ManagedObject) {
  "use strict";

  /**
   * One form dialog for everything that is entered in the app: resources,
   * login, password, profile and settings.
   *
   * open({title, fields, data, submit, cancel, text, intro, onSubmit(data) → Promise, extra: [Button], width})
   * onSubmit gets the entered values; if it rejects, the dialog stays open and
   * shows the message. Returns a promise: the result of onSubmit, or
   * undefined if the user cancelled.
   * text(key, args, optional) translates; errorText(error) formats errors.
   */

  var EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

  function defaultOf(f) {
    if (f.v !== undefined) {
      return f.v;
    }
    switch (f.t) {
      case "bool": return false;
      case "multi": return [];
      case "number": return 0;
      case "select": return f.options[0];
      default: return "";
    }
  }

  function emptyOf(f) {
    return f.t === "bool" ? false : f.t === "number" ? 0 : f.t === "multi" ? [] : "";
  }

  /** Texts of users must not be parsed as bindings. */
  function plain(s) {
    return ManagedObject.escapeSettingsValue(s);
  }

  function sampleOf(f, oData) {
    return JSON.stringify(f.samples.of[oData[f.samples.by]] || {}, null, 2);
  }

  function isEmpty(v) {
    return v === undefined || v === null || (typeof v === "string" && v.trim() === "") || (Array.isArray(v) && v.length === 0);
  }

  /** Error key per field; {} if everything is fine. */
  function validate(aFields, oData, bEdit) {
    var m = {};
    aFields.forEach(function (f) {
      if (f.only && oData[f.only.f] !== f.only.v) {
        return;
      }
      var v = oData[f.f];
      if (isEmpty(v)) {
        if ((f.req && !(bEdit && f.optionalOnEdit)) || f.only) {
          m[f.f] = "required";
        }
      } else if (f.t === "email" && !EMAIL.test(v)) {
        m[f.f] = "invalidEmail";
      } else if (f.t === "number" && !/^-?\d+$/.test(String(v).trim())) {
        m[f.f] = "invalidNumber";
      } else if (f.same && v !== oData[f.same]) {
        m[f.f] = "passwordsDiffer";
      }
    });
    return m;
  }

  /** The values to send: converted, without repeated and hidden fields. */
  function payload(aFields, oData, oOriginal) {
    var o = {};
    aFields.forEach(function (f) {
      if (f.same || f.t === "info") {
        return;
      }
      var v = oData[f.f];
      if (f.only && oData[f.only.f] !== f.only.v) {
        v = "";
      }
      if (f.t === "number") {
        v = parseInt(v, 10);
      } else if (typeof v === "string" && f.t !== "password" && f.t !== "area") {
        v = v.trim();
      }
      if (oOriginal ? JSON.stringify(v) !== JSON.stringify(oOriginal[f.f] === undefined ? "" : oOriginal[f.f]) : !isEmpty(v)) {
        o[f.f] = v;
      }
    });
    return o;
  }

  function createControl(f, o, fnChange) {
    var sPath = "{/data/" + f.f + "}";
    var sState = "{= ${/errors/" + f.f + "} ? 'Error' : 'None' }";
    var sStateText = "{/errors/" + f.f + "}";
    var sHint = f.hint ? (o.text(f.hint, null, true) || f.hint) : "";
    var oControl, oItem;
    switch (f.t) {
      case "info":
        return new Text({ text: sPath });
      case "area":
        return new TextArea({ value: sPath, rows: f.rows || 3, width: "100%", valueState: sState, valueStateText: sStateText, liveChange: fnChange });
      case "bool":
        return new Switch({ state: sPath, customTextOn: o.text("yes"), customTextOff: o.text("no") });
      case "select":
      case "multi":
      case "ref":
        oControl = f.t === "multi"
          ? new MultiComboBox({ selectedKeys: sPath, width: "100%", valueState: sState, valueStateText: sStateText, selectionChange: fnChange })
          : new Select({ selectedKey: sPath, width: "100%", valueState: sState, valueStateText: sStateText, change: fnChange, forceSelection: false });
        if (f.options) {
          f.options.forEach(function (s) {
            var sText = f.labels ? o.text(f.labels + s) : o.enumText(s);
            oItem = new Item({ key: s, text: plain(sText) });
            oControl.addItem(oItem);
          });
        } else {
          oControl.setBusyIndicatorDelay(0).setBusy(true);
          o.load(f).then(function (aRows) {
            if (f.t === "ref" && !f.req) {
              oControl.addItem(new Item({ key: "", text: "—" }));
            }
            aRows.forEach(function (r) {
              oControl.addItem(new Item({ key: r.id, text: plain(r[f.text] || r.id) }));
            });
            // the keys were bound before the items existed
            if (f.t === "ref") {
              oControl.setSelectedKey(oControl.getModel().getProperty("/data/" + f.f));
            } else {
              oControl.setSelectedKeys(oControl.getModel().getProperty("/data/" + f.f));
            }
          }).catch(function (e) {
            oControl.getModel().setProperty("/error", o.errorText(e));
          }).finally(function () {
            oControl.setBusy(false);
          });
        }
        return oControl;
      default:
        return new Input({
          value: sPath, type: { password: "Password", email: "Email", number: "Number" }[f.t] || "Text", placeholder: sHint,
          valueState: sState, valueStateText: sStateText, valueLiveUpdate: true, liveChange: fnChange, submit: o.submitForm,
          showValueHelp: false
        });
    }
  }

  return {
    validate: validate,
    payload: payload,
    defaultOf: defaultOf,

    open: function (o) {
      return new Promise(function (resolve) {
        var bEdit = !!o.data;
        var aFields = o.fields.filter(function (f) { return !bEdit || !f.createOnly; });
        var oData = {};
        aFields.forEach(function (f) {
          var v = bEdit ? o.data[f.f] : defaultOf(f);
          if (v === undefined || v === null) {
            v = emptyOf(f);
          }
          oData[f.f] = Array.isArray(v) ? v.slice() : v;
        });
        aFields.forEach(function (f) {
          if (f.samples && !oData[f.f]) {
            oData[f.f] = sampleOf(f, oData);
          }
        });
        var oModel = new JSONModel({ data: oData, errors: {}, error: "", busy: false });
        var bDone = false;
        var oDialog;

        var fnSubmit = function () {
          if (oModel.getProperty("/busy")) {
            return;
          }
          var mErrors = validate(aFields, oData, bEdit);
          Object.keys(mErrors).forEach(function (k) { mErrors[k] = o.text(mErrors[k]); });
          oModel.setProperty("/errors", mErrors);
          oModel.setProperty("/error", "");
          if (Object.keys(mErrors).length) {
            var iFirst = aFields.findIndex(function (f) { return mErrors[f.f]; });
            mControls[aFields[iFirst].f].focus();
            return;
          }
          oModel.setProperty("/busy", true);
          Promise.resolve(o.onSubmit(payload(aFields, oData, bEdit && !o.sendAll ? o.data : null))).then(function (vResult) {
            bDone = true;
            resolve(vResult === undefined ? true : vResult);
            oDialog.close();
          }, function (oError) {
            oModel.setProperty("/error", o.errorText(oError));
          }).finally(function () {
            oModel.setProperty("/busy", false);
          });
        };

        var mControls = {};
        var oOptions = Object.assign({}, o, { submitForm: fnSubmit });
        var oForm = new SimpleForm({ editable: true, layout: "ResponsiveGridLayout", labelSpanXL: 4, labelSpanL: 4, labelSpanM: 4, labelSpanS: 12, adjustLabelSpan: false });
        aFields.forEach(function (f) {
          var fnChange = function () {
            oModel.setProperty("/errors/" + f.f, "");
            // a sample that was not touched follows the selected type
            aFields.forEach(function (g) {
              if (g.samples && g.samples.by === f.f) {
                var bUntouched = Object.keys(g.samples.of).some(function (k) {
                  return JSON.stringify(g.samples.of[k], null, 2) === oData[g.f];
                });
                if (bUntouched || !oData[g.f]) {
                  oModel.setProperty("/data/" + g.f, sampleOf(g, oData));
                }
              }
            });
          };
          var oControl = createControl(f, oOptions, fnChange);
          mControls[f.f] = oControl;
          var oLabel = new Label({ text: o.text(f.l), required: !!((f.req && !(bEdit && f.optionalOnEdit)) || f.only), labelFor: oControl });
          if (f.only) {
            var sVisible = "{= ${/data/" + f.only.f + "} === '" + f.only.v + "' }";
            oLabel.bindProperty("visible", { path: "/data/" + f.only.f, formatter: function (v) { return v === f.only.v; } });
            oControl.applySettings({ visible: sVisible });
          }
          oForm.addContent(oLabel);
          oForm.addContent(oControl);
        });

        var aContent = [new MessageStrip({ text: "{/error}", type: "Error", showIcon: true, visible: "{= !!${/error} }" }).addStyleClass("sapUiSmallMargin")];
        if (o.intro) {
          aContent.push(new MessageStrip({ text: plain(o.intro), type: o.introType || "Information", showIcon: true }).addStyleClass("sapUiSmallMargin"));
        }
        aContent.push(oForm);

        var aButtons = (o.extra || []).slice();
        aButtons.push(new Button({ text: o.submit || o.text("save"), type: "Emphasized", press: fnSubmit, enabled: "{= !${/busy} }" }).addStyleClass("agentryFormSubmit"));
        if (o.cancel !== false) {
          aButtons.push(new Button({ text: o.cancel || o.text("cancel"), press: function () { oDialog.close(); } }));
        }
        oDialog = new Dialog(o.id, {
          title: plain(o.title), icon: o.icon, contentWidth: o.width || "38rem", content: aContent, buttons: aButtons, busyIndicatorDelay: 200,
          busy: "{/busy}",
          escapeHandler: o.cancel === false ? function (oPromise) { oPromise.reject(); } : undefined,
          afterOpen: function () {
            var oFirst = aFields.find(function (f) { return f.focus; });
            if (oFirst) {
              mControls[oFirst.f].focus();
            }
          },
          afterClose: function () {
            oDialog.destroy();
            if (!bDone) {
              resolve(undefined);
            }
          }
        });
        oDialog.setModel(oModel);
        if (o.onOpen) {
          o.onOpen(oDialog, oModel);
        }
        oDialog.open();
      });
    }
  };
});
