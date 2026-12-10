sap.ui.define([
  "uim/destination/controller/BaseController",
  "sap/m/MessageBox"
], function (BaseController, MessageBox) {
  "use strict";

  /**
   * Keystores (client certificates) and truststores of the tenant: upload
   * (PEM text or a base64 encoded DER / PKCS#12 / JKS file), validity and
   * usage. A certificate a destination refers to cannot be deleted.
   */
  return BaseController.extend("uim.destination.controller.Certificates", {
    onInit: function () {
      this.attachPage("certificates", "navCertificates", "", function () {
        this.onFilter();
      });
    },

    onFilter: function () {
      var view = this.getModel("view");
      this.applyFilters("certificatesTable", this.eqFilters({
        id: view.getProperty("/focusCertificate"),
        kind: view.getProperty("/certKind"),
        certificateStatus: view.getProperty("/certStatus")
      }));
    },

    onClearFilter: function () {
      this.resetFilters({ focusCertificate: "", certKind: "", certStatus: "" }, this.onFilter);
    },

    onShowAll: function () {
      this.resetFilters({ focusCertificate: "" }, this.onFilter);
    },

    /** Details of a certificate (subject, issuer, serial number, fingerprint, validity). */
    onCertificateDetails: function (event) {
      var c = event.getParameter("listItem").getBindingContext().getObject();
      var line = function (key, value) {
        return this.text(key) + ": " + (value || "—");
      }.bind(this);
      MessageBox.information([
        line("colKind", this.formatter.enumText.call(this, c.kind)),
        line("colFormat", c.format ? c.format.toUpperCase() : ""),
        line("colSubject", c.subject),
        line("colIssuer", c.issuer),
        line("colSerialNumber", c.serialNumber),
        line("colFingerprint", c.fingerprint),
        line("colValidFrom", this.formatter.dateTime(c.validFrom)),
        line("colValidTo", this.formatter.dateTime(c.validTo)),
        line("colValidity", this.formatter.enumText.call(this, c.certificateStatus)),
        line("colUsedBy", String(c.usage || 0))
      ].join("\n"), { title: c.name, contentWidth: "36rem" });
    },


    /** A chosen file: PEM as text, every other format base64 encoded. */
    onCertificateFile: function (event) {
      var file = event.getParameter("files") && event.getParameter("files")[0];
      if (!file) {
        return;
      }
      var view = this.getModel("view");
      var lower = file.name.toLowerCase();
      var format = (/\.(p12|pfx|jks|der|cer|crt|pem)$/.exec(lower) || [])[1] || "pem";
      var reader = new FileReader();
      reader.onload = function () {
        var bytes = new Uint8Array(reader.result);
        var text = "";
        for (var i = 0; i < bytes.length; i++) {
          text += String.fromCharCode(bytes[i]);
        }
        var isPem = text.indexOf("-----BEGIN") >= 0;
        view.setProperty("/form/certificate/format", isPem ? "pem" : ({ cer: "der", crt: "der", pem: "der" })[format] || format);
        view.setProperty("/form/certificate/content", isPem ? text : window.btoa(text));
        if (!view.getProperty("/form/certificate/name")) {
          view.setProperty("/form/certificate/name", file.name);
        }
      };
      reader.readAsArrayBuffer(file);
    }
  });
});
