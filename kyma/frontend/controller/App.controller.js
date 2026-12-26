sap.ui.define([
  "uim/kyma/controller/BaseController",
  "sap/ui/core/format/DateFormat",
  "sap/m/MessageToast",
  "uim/kyma/model/api",
  "uim/kyma/model/catalog",
  "uim/kyma/model/preferences"
], function (BaseController, DateFormat, MessageToast, api, catalog, preferences) {
  "use strict";

  var SUGGEST_DELAY = 250;
  var PRIORITIES = { error: "High", warning: "Medium", success: "None", information: "None" };

  /** Login and shell: search, notifications, help and the user menu around the pages. */
  return BaseController.extend("uim.kyma.controller.App", {

    onInit: function () {
      this._applyDensity();
      this.byId("root").setBusy(true);
      this.getOwnerComponent().loadSession().then(this._enter.bind(this), function (oError) {
        this._showLogin();
        this.getModel("ui").setProperty("/login/error", this.errorText(oError));
      }.bind(this)).finally(function () {
        this.byId("root").setBusy(false);
      }.bind(this));
    },

    onExit: function () {
      window.clearInterval(this._iPoll);
      window.clearTimeout(this._iSuggest);
    },

    // ── Login ───────────────────────────────────────────────────────────

    /** Continue with a session: login, forced password change or the app. */
    _enter: function (oSession) {
      this._applyDensity();
      if (!oSession.authenticated) {
        this._showLogin();
        if (oSession.reason && oSession.reason !== "SessionEnded") {
          this.getModel("ui").setProperty("/login/error", this.getTextOr("error" + oSession.reason, oSession.reason));
        }
        return;
      }
      if (oSession.user.mustChangePassword) {
        this._openPassword(true);
        return;
      }
      this.byId("root").to(this.byId("shellPage"), "show");
      this.getOwnerComponent().startRouting();
      this._loadNotifications();
      this._startPolling();
      if (this._sLoginLanguage) {
        this._changePreferences({ language: this._sLoginLanguage });
        this._sLoginLanguage = "";
      }
    },

    _showLogin: function () {
      var oUi = this.getModel("ui");
      if (!oUi.getProperty("/login/tenant")) {
        oUi.setProperty("/login/tenant", this.getModel("session").getProperty("/defaultTenant") || "");
      }
      this.byId("root").to(this.byId("loginPage"), "show");
      window.setTimeout(function () { this.byId("loginUser").focus(); }.bind(this), 100);
    },

    onLogin: function () {
      var oUi = this.getModel("ui");
      var oLogin = oUi.getProperty("/login");
      if (oLogin.busy) {
        return;
      }
      if (!oLogin.tenant.trim() || !oLogin.userName.trim() || !oLogin.password) {
        oUi.setProperty("/login/error", this.getText("loginIncomplete"));
        return;
      }
      oUi.setProperty("/login/busy", true);
      oUi.setProperty("/login/error", "");
      api.post("session/login", { tenant: oLogin.tenant.trim(), userName: oLogin.userName.trim(), password: oLogin.password })
        .then(function (oSession) {
          this._enter(this.getOwnerComponent().setSession(oSession));
        }.bind(this))
        .catch(function (oError) {
          oUi.setProperty("/login/error", this.errorText(oError));
        }.bind(this))
        .finally(function () {
          oUi.setProperty("/login/password", "");
          oUi.setProperty("/login/busy", false);
        });
    },

    onLogout: function () {
      if (!this.getModel("session").getProperty("/builtIn")) {
        window.location.assign("do/logout"); // the approuter ends the XSUAA session
        return;
      }
      api.post("session/logout").then(function () {
        window.location.replace(window.location.pathname);
      }, this.showError.bind(this));
    },

    // ── Password ────────────────────────────────────────────────────────

    onPassword: function () {
      this._closeMenu();
      this._openPassword(false);
    },

    _openPassword: function (bForced) {
      this.getModel("ui").setProperty("/password", { forced: bForced, current: "", next: "", repeat: "", error: "" });
      this.openDialog("PasswordDialog");
    },

    onSavePassword: function () {
      var oUi = this.getModel("ui");
      var oPassword = oUi.getProperty("/password");
      var iMinimum = this.getModel("session").getProperty("/minPasswordLength");
      var sError = "";
      if (!oPassword.current || !oPassword.next) {
        sError = this.getText("passwordIncomplete");
      } else if (oPassword.next !== oPassword.repeat) {
        sError = this.getText("passwordMismatch");
      } else if (Array.from(oPassword.next).length < iMinimum) {
        sError = this.getText("passwordRule", [iMinimum]);
      }
      oUi.setProperty("/password/error", sError);
      if (sError) {
        return;
      }
      api.post("session/password", { currentPassword: oPassword.current, newPassword: oPassword.next }).then(function (oSession) {
        var oData = this.getOwnerComponent().setSession(oSession);
        this.byId("passwordDialog").close();
        oUi.setProperty("/password", {});
        MessageToast.show(this.getText("passwordChanged"));
        if (oPassword.forced) {
          this._enter(oData);
        }
      }.bind(this)).catch(function (oError) {
        oUi.setProperty("/password/error", this.errorText(oError));
      }.bind(this));
    },

    onCancelPassword: function () {
      if (this.getModel("ui").getProperty("/password/forced")) {
        this.onLogout();
      } else {
        this.byId("passwordDialog").close();
        this.getModel("ui").setProperty("/password", {});
      }
    },

    /** Escape must not skip a forced change. */
    onPasswordEscape: function (oPromise) {
      if (this.getModel("ui").getProperty("/password/forced")) {
        oPromise.reject();
      } else {
        this.getModel("ui").setProperty("/password", {});
        oPromise.resolve();
      }
    },

    // ── User menu ───────────────────────────────────────────────────────

    onUserMenu: function (oEvent) {
      this._toggle("UserMenu", oEvent.getParameter("avatar") || oEvent.getSource());
    },

    _toggle: function (sFragment, oSource) {
      this.loadOnce(sFragment).then(function (oPopover) {
        if (oPopover.isOpen()) {
          oPopover.close();
        } else {
          oPopover.openBy(oSource);
        }
      });
    },

    _closeMenu: function () {
      var oMenu = this.byId("userMenu");
      if (oMenu) {
        oMenu.close();
      }
    },

    onLanguageChange: function (oEvent) {
      var sLanguage = oEvent.getParameter("selectedItem").getKey();
      if (!this.getModel("session").getProperty("/authenticated")) {
        this._sLoginLanguage = sLanguage; // the choice on the login page is kept in the account after the login
      }
      this._changePreferences({ language: sLanguage });
    },

    /** Apply preferences at once and keep them in the account. */
    _changePreferences: function (oChanges) {
      var oSession = this.getModel("session");
      this.getOwnerComponent().setPreferences(oChanges);
      this._applyDensity();
      this._translateNotifications();
      var oProfile = Object.assign({}, oChanges);
      delete oProfile.pollSeconds; // belongs to the browser
      if (!oSession.getProperty("/authenticated") || !oSession.getProperty("/builtIn") || !Object.keys(oProfile).length) {
        return Promise.resolve();
      }
      return api.patch("session/profile", oProfile).then(this.getOwnerComponent().setSession.bind(this.getOwnerComponent()))
        .catch(this.showError.bind(this));
    },

    _applyDensity: function () {
      var oView = this.getView();
      var sClass = this.densityClass();
      oView.toggleStyleClass("sapUiSizeCompact", sClass === "sapUiSizeCompact");
      oView.toggleStyleClass("sapUiSizeCozy", sClass === "sapUiSizeCozy");
    },

    onProfile: function () {
      this._closeMenu();
      var oUser = this.getModel("session").getProperty("/user");
      this.getModel("ui").setProperty("/profile", { displayName: oUser.displayName, email: oUser.email });
      this.openDialog("ProfileDialog");
    },

    onSaveProfile: function () {
      api.patch("session/profile", this.getModel("ui").getProperty("/profile")).then(function (oSession) {
        this.getOwnerComponent().setSession(oSession);
        this.byId("profileDialog").close();
        MessageToast.show(this.getText("saved"));
      }.bind(this)).catch(this.showError.bind(this));
    },

    onSettings: function () {
      this._closeMenu();
      var oUi = this.getModel("ui");
      oUi.setProperty("/settings", Object.assign({}, oUi.getProperty("/preferences")));
      this.openDialog("SettingsDialog");
    },

    onSaveSettings: function () {
      this._changePreferences(this.getModel("ui").getProperty("/settings")).then(function () {
        this._startPolling();
        this.byId("settingsDialog").close();
        MessageToast.show(this.getText("saved"));
      }.bind(this));
    },

    // ── Navigation and help ─────────────────────────────────────────────

    onHome: function () {
      this.getRouter().navTo("main", { tab: "overview" });
    },

    onAdministration: function () {
      this.getRouter().navTo("administration", {});
    },

    /** The file storage is part of the web console, which shares the session. */
    onFiles: function () {
      window.location.assign(this.getModel("session").getProperty("/consolePath") + "/files");
    },

    onHelp: function () {
      var bAdministration = window.location.hash.indexOf("administration") >= 0;
      this.getModel("ui").setProperty("/helpTopic", bAdministration ? "access" : "start");
      this.openDialog("HelpDialog");
    },

    // ── Central search ──────────────────────────────────────────────────

    onSuggest: function (oEvent) {
      var sTerm = (oEvent.getParameter("suggestValue") || "").trim();
      window.clearTimeout(this._iSuggest);
      if (sTerm.length < 2) {
        this.getModel("ui").setProperty("/search/hits", []);
        return;
      }
      this._iSuggest = window.setTimeout(function () {
        this._search(sTerm, 8).then(function (bCurrent) {
          if (bCurrent) {
            this.byId("searchManager").suggest(true);
          }
        }.bind(this)).catch(function () { /* suggestions are optional */ });
      }.bind(this), SUGGEST_DELAY);
    },

    onSearch: function (oEvent) {
      window.clearTimeout(this._iSuggest);
      var oItem = oEvent.getParameter("suggestionItem");
      var sTerm = (oEvent.getParameter("query") || "").trim();
      if (oItem) {
        this._openHit(oItem.getBindingContext("ui").getObject());
      } else if (sTerm && !oEvent.getParameter("clearButtonPressed")) {
        this._search(sTerm, 100).then(function (bCurrent) {
          return bCurrent && this.openDialog("SearchDialog");
        }.bind(this)).catch(this.showError.bind(this));
      }
    },

    /** Resolves with false if a newer search has started meanwhile. */
    _search: function (sTerm, iLimit) {
      var iRequest = this._iSearch = (this._iSearch || 0) + 1;
      return api.get("search?limit=" + iLimit + "&q=" + encodeURIComponent(sTerm)).then(function (oResult) {
        if (iRequest !== this._iSearch) {
          return false;
        }
        this.getModel("ui").setProperty("/search", {
          term: sTerm,
          summary: this.getText("searchSummary", [oResult.count, sTerm]),
          hits: oResult.items.map(function (oHit) {
            return Object.assign({}, oHit, {
              key: oHit.type + ":" + oHit.id,
              icon: catalog[oHit.type].icon,
              typeText: this.getText("type_" + oHit.type),
              details: [oHit.context, oHit.description, this.formatter.enumText(oHit.status)].filter(Boolean).join(" · ")
            });
          }, this)
        });
        return true;
      }.bind(this));
    },

    onHitPress: function (oEvent) {
      this.byId("searchDialog").close();
      this._openHit(oEvent.getSource().getBindingContext("ui").getObject());
    },

    _openHit: function (oHit) {
      this.openTarget(oHit.type, oHit.id, oHit.name);
    },

    // ── Notifications ───────────────────────────────────────────────────

    onNotifications: function (oEvent) {
      this._loadNotifications();
      this._toggle("NotificationsPopover", oEvent.getParameter("button") || oEvent.getSource());
    },

    _startPolling: function () {
      window.clearInterval(this._iPoll);
      var iSeconds = Number(this.getModel("ui").getProperty("/preferences/pollSeconds"));
      if (iSeconds > 0) {
        this._iPoll = window.setInterval(function () {
          if (!document.hidden) {
            this._loadNotifications();
          }
        }.bind(this), iSeconds * 1000);
      }
    },

    _loadNotifications: function () {
      return api.get("notifications").then(function (oResult) {
        this._aNotifications = oResult.items;
        this._translateNotifications();
      }.bind(this)).catch(function () { /* the next poll tries again */ });
    },

    /** The backend delivers kinds and arguments; the texts depend on the language. */
    _translateNotifications: function () {
      var aItems = this._aNotifications || [];
      var oFormat = DateFormat.getDateTimeInstance({ relative: true, relativeScale: "auto", relativeStyle: "short" });
      this.getModel("ui").setProperty("/notifications", {
        unread: aItems.filter(function (n) { return !n.read; }).length,
        items: aItems.map(function (n) {
          var aArgs = n.arguments.slice();
          aArgs[0] = this.getTextOr("type_" + aArgs[0], aArgs[0]);
          if (n.kind === "settled") {
            aArgs[2] = this.formatter.enumText(aArgs[2]);
          }
          return Object.assign({}, n, {
            title: this.getText("notification_" + n.kind, aArgs),
            time: oFormat.format(new Date(n.createdAt)),
            priority: PRIORITIES[n.severity]
          });
        }, this)
      });
    },

    onNotificationPress: function (oEvent) {
      var oItem = oEvent.getSource().getBindingContext("ui").getObject();
      this.byId("notificationsPopover").close();
      if (!oItem.read) {
        api.post("notifications/" + encodeURIComponent(oItem.id) + "/read")
          .then(this._loadNotifications.bind(this)).catch(this.showError.bind(this));
      }
      this.openTarget(oItem.targetType, oItem.targetId, oItem.arguments[1]);
    },

    onMarkAllRead: function () {
      api.post("notifications/read").then(this._loadNotifications.bind(this)).catch(this.showError.bind(this));
    }
  });
});
