sap.ui.define([
  "sap/ui/core/UIComponent",
  "sap/ui/core/Fragment",
  "sap/ui/model/odata/v4/ODataModel",
  "sap/ui/model/json/JSONModel",
  "uim/eventmesh/model/models",
  "uim/eventmesh/model/session",
  "uim/eventmesh/model/settings"
], function (UIComponent, Fragment, ODataModel, JSONModel, models, session, settings) {
  "use strict";

  return UIComponent.extend("uim.eventmesh.Component", {
    metadata: {
      manifest: "json",
      interfaces: ["sap.ui.core.IAsyncContentCreation"]
    },

    /**
     * Login first: the OData model is created only after the session is
     * known, so that $metadata and every request carry the bearer token of
     * the built-in login (authMode "jwt"). Behind the approuter (XSUAA) or
     * in open mode there is no login dialog. The UI language follows the
     * profile of the user (en, de); a different one reloads the app once.
     * Theme and density come from the settings of this browser.
     */
    init: function () {
      UIComponent.prototype.init.apply(this, arguments);
      this.setModel(models.createDeviceModel(), "device");
      this.setModel(models.createViewModel(), "view");
      this.setModel(session.createSessionModel(), "session");
      this.getModel("view").setProperty("/settings", settings.apply(settings.load()));

      session.loadConfig().then(function (config) {
        this._authConfig = config;
        var stored = session.stored();
        if (!config.loginRequired || stored) {
          return stored;
        }
        return this.showLogin();
      }.bind(this)).then(function (current) {
        var language = current && current.user && current.user.language;
        if (language && session.switchLanguage(language)) {
          return; // reloads in the language of the profile
        }
        session.apply(this.getModel("session"), this._authConfig, current);
        this.setModel(this.createDataModel(current ? current.token : ""));
        this.startRouter();
        if (current) {
          session.scheduleExpiry(current, this.onSessionExpired.bind(this));
        }
      }.bind(this));
    },

    /** Start the router; an empty hash opens the start page of the settings. */
    startRouter: function () {
      var router = this.getRouter();
      var start = this.getModel("view").getProperty("/settings/startPage");
      if (!window.location.hash.replace(/^#\/?/, "") && start && start !== "overview") {
        window.history.replaceState(window.history.state, "", "#/" + start);
      }
      router.initialize();
    },

    createDataModel: function (token) {
      var source = this.getManifestEntry("/sap.app/dataSources/mainService");
      var model = new ODataModel({
        serviceUrl: source.uri,
        operationMode: "Server",
        autoExpandSelect: true,
        earlyRequests: true,
        groupId: "$auto",
        httpHeaders: token ? { Authorization: "Bearer " + token } : {}
      });
      model.setSizeLimit(1000); // the reference fields of the dialogs list every broker, queue, …
      return model;
    },

    /** Modal login dialog (with language choice); resolves with the new session. */
    showLogin: function () {
      var form = new JSONModel({ username: "", password: "", tenant: "", error: "", busy: false, showTenant: false,
        language: session.currentLanguage() });
      return new Promise(function (resolve) {
        var handler = {
          onEscape: function (promise) {
            promise.reject(); // the login cannot be skipped
          },
          onToggleTenant: function () {
            form.setProperty("/showTenant", !form.getProperty("/showTenant"));
          },
          onLoginLanguage: function (event) {
            session.switchLanguage(event.getParameter("item").getKey());
          },
          onLogin: function () {
            var data = form.getData();
            if (!data.username || !data.password) {
              form.setProperty("/error", this.getModel("i18n").getResourceBundle().getText("loginMissing"));
              return;
            }
            form.setProperty("/busy", true);
            session.login(data.username.trim(), data.password, data.tenant.trim()).then(function (s) {
              this._loginDialog.close();
              resolve(s);
            }.bind(this), function (error) {
              form.setProperty("/password", "");
              form.setProperty("/error", error.message);
            }).finally(function () {
              form.setProperty("/busy", false);
            });
          }.bind(this)
        };
        Fragment.load({ name: "uim.eventmesh.fragment.LoginDialog", controller: handler }).then(function (dialog) {
          this._loginDialog = dialog;
          dialog.setModel(form, "login");
          dialog.setModel(this.getModel("i18n"), "i18n");
          dialog.open();
        }.bind(this));
      }.bind(this));
    },

    /** The token ran out: log in again. */
    onSessionExpired: function () {
      session.logout("").then(function () {
        window.location.reload();
      });
    },

    /** Drop the token and start over (login dialog). */
    logout: function () {
      session.logout(this.getModel("session").getProperty("/token")).then(function () {
        window.location.hash = "";
        window.location.reload();
      });
    }
  });
});
