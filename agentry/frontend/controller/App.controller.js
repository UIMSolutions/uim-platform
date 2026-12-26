sap.ui.define([
  "uim/agentry/controller/BaseController",
  "sap/ui/core/Fragment",
  "sap/ui/Device",
  "sap/m/ActionSheet",
  "sap/m/Button",
  "sap/m/MessageBox",
  "sap/m/MessageToast",
  "uim/agentry/model/api",
  "uim/agentry/model/resources",
  "uim/agentry/model/notifications",
  "uim/agentry/model/settings"
], function (BaseController, Fragment, Device, ActionSheet, Button, MessageBox, MessageToast, api, resources, notifications, settings) {
  "use strict";

  var GROUPS = [
    { key: "develop", icon: "sap-icon://developer-settings" },
    { key: "operate", icon: "sap-icon://machine" },
    { key: "connect", icon: "sap-icon://chain-link" },
    { key: "admin", icon: "sap-icon://key-user-settings" }
  ];
  var HELP_TOPICS = ["start", "develop", "metadata", "operate", "clients", "access", "tenants", "header"];
  var MIN_SEARCH = 2;
  var WIDE = 900; // from this window width on, the navigation stays open

  /** The shell: login, header (search, notifications, help, user menu) and navigation. */
  return BaseController.extend("uim.agentry.controller.App", {

    onInit: function () {
      this._mFragments = {};
      this._oSettings = settings.load();
      this.getRouter().attachRouteMatched(this._onRouteMatched, this);
      api.onExpired(this._onSessionExpired.bind(this));
      this._fitNavigation({ width: Device.resize.width });
      Device.resize.attachHandler(this._fitNavigation, this);
      this._start();
    },

    onExit: function () {
      Device.resize.detachHandler(this._fitNavigation, this);
      clearInterval(this._iPoll);
      clearTimeout(this._iSuggest);
      api.onExpired(null);
    },

    // ── session ─────────────────────────────────────────────────────────

    _start: function () {
      return this.getOwnerComponent().loadSession().then(function (bActive) {
        return bActive ? this._enter() : this._login();
      }.bind(this)).catch(function (oError) {
        MessageBox.error(this.errorText(oError), {
          actions: [this.getText("retry")],
          onClose: this._start.bind(this)
        });
      }.bind(this));
    },

    _login: function (sIntro) {
      if (this._bLoginOpen) {
        return Promise.resolve();
      }
      this._bLoginOpen = true;
      var oSession = this.getSession();
      return this.openForm({
        id: "loginDialog", title: this.getText("loginTitle"), icon: "sap-icon://log", width: "26rem", submit: this.getText("login"),
        cancel: false, intro: sIntro,
        fields: [
          { f: "username", l: "colUser", req: true, focus: true, v: this._sLastUser || "" },
          { f: "password", l: "password", t: "password", req: true },
          { f: "tenant", l: "colTenant", v: this._sLastTenant || oSession.defaultTenant }
        ],
        extra: [new Button({
          text: this.getText("language_" + settings.getLanguage()), icon: "sap-icon://world", type: "Transparent",
          tooltip: this.getText("colLanguage"), press: this._chooseLanguage.bind(this)
        })],
        onSubmit: function (oData) {
          return api.post("auth/login", oData).then(function (oResult) {
            this._sLastUser = oResult.user.id;
            this._sLastTenant = oResult.user.tenant;
            api.setToken(oResult.access_token);
            this.getOwnerComponent().setUser(oResult.user);
          }.bind(this));
        }.bind(this)
      }).then(function () {
        this._bLoginOpen = false;
        return this._applyProfileLanguage() ? undefined : this._enter();
      }.bind(this));
    },

    /** In the login dialog: the choice outlives the login. */
    _chooseLanguage: function (oEvent) {
      var oSheet = new ActionSheet({
        placement: "Vertical",
        buttons: settings.LANGUAGES.map(function (s) {
          return new Button({
            text: this.getText("language_" + s),
            press: function () {
              try {
                window.sessionStorage.setItem("uim.agentry.languagePicked", "1");
              } catch (e) { /* private mode */ }
              settings.switchLanguage(s);
            }
          });
        }, this),
        afterClose: function () { oSheet.destroy(); }
      });
      oSheet.openBy(oEvent.getSource());
    },

    /** The language of the profile wins, unless it was just chosen in the login dialog. */
    _applyProfileLanguage: function () {
      var oSession = this.getSession();
      var bPicked = false;
      try {
        bPicked = !!window.sessionStorage.getItem("uim.agentry.languagePicked");
        window.sessionStorage.removeItem("uim.agentry.languagePicked");
      } catch (e) { /* private mode */ }
      if (oSession.mustChangePassword || !oSession.language || oSession.language === settings.getLanguage()) {
        return false;
      }
      if (bPicked) {
        api.patch("auth/me", { language: settings.getLanguage() }).then(this._setUser.bind(this), this.showError.bind(this));
        return false;
      }
      return settings.switchLanguage(oSession.language);
    },

    _setUser: function (oUser) {
      this.getOwnerComponent().setUser(oUser);
    },

    _enter: function () {
      if (this.getSession().mustChangePassword) {
        return this._changePassword(true).then(function () {
          return this._applyProfileLanguage() ? undefined : this._enter();
        }.bind(this));
      }
      this._buildNavigation();
      if (!this._bEntered && !window.location.hash.replace(/^#\/?/, "") && this._oSettings.startPage !== "overview") {
        this.getRouter().getHashChanger().replaceHash(this._oSettings.startPage);
      }
      this._bEntered = true;
      this.getOwnerComponent().startSession();
      this._poll();
      return Promise.resolve();
    },

    _leave: function () {
      clearInterval(this._iPoll);
      api.setToken("");
      this._closePopovers();
      this.getOwnerComponent().stopSession();
      this.getOwnerComponent().setUser(null);
      this.getModel("ui").setProperty("/notifications", { unread: 0, items: [], error: "" });
      this.getModel("ui").setProperty("/search", []);
      this.getModel("ui").setProperty("/navigation", []);
    },

    _onSessionExpired: function (oError) {
      if (!this.getSession().active) {
        return;
      }
      if (!this.getSession().localLogin) {
        window.location.reload(); // the approuter shows the login page of SAP BTP
        return;
      }
      this._leave();
      this._login(this.getText(oError.code === "TenantSuspended" ? "error_TenantSuspended" : "error_SessionExpired"));
    },

    onLogout: function () {
      this._closePopovers();
      MessageBox.confirm(this.getText("confirmLogout"), {
        actions: [this.getText("logout"), MessageBox.Action.CANCEL],
        emphasizedAction: this.getText("logout"),
        onClose: function (sAction) {
          if (sAction !== this.getText("logout")) {
            return;
          }
          if (this.getSession().mode === "xsuaa") {
            window.location.assign(sap.ui.require.toUrl("uim/agentry") + "/do/logout");
            return;
          }
          var fnDone = function () {
            this._leave();
            this._login();
          }.bind(this);
          api.post("auth/logout").then(fnDone, fnDone);
        }.bind(this)
      });
    },

    // ── user menu ───────────────────────────────────────────────────────

    onAvatarPressed: function (oEvent) {
      this._openPopover("UserMenu", oEvent.getParameter("avatar") || oEvent.getSource());
    },

    onChangePassword: function () {
      this._closePopovers();
      this._changePassword(false);
    },

    _changePassword: function (bForced) {
      var iMin = this.getSession().minPasswordLength;
      return this.openForm({
        id: "passwordDialog", title: this.getText("changePassword"), icon: "sap-icon://key", width: "32rem",
        cancel: bForced ? false : undefined, intro: this.getText(bForced ? "passwordForced" : "passwordRules", [iMin]),
        introType: bForced ? "Warning" : "Information",
        fields: [
          { f: "currentPassword", l: "currentPassword", t: "password", req: true, focus: true },
          { f: "newPassword", l: "newPassword", t: "password", req: true },
          { f: "repeat", l: "repeatPassword", t: "password", req: true, same: "newPassword" }
        ],
        onSubmit: function (oData) {
          return api.post("auth/password", oData).then(function (oResult) {
            api.setToken(oResult.access_token);
            this._setUser(oResult.user);
            if (!bForced) {
              this.getOwnerComponent().startSession(); // the old token of the service model has ended
            }
            MessageToast.show(this.getText("passwordChanged"));
          }.bind(this));
        }.bind(this)
      });
    },

    onEditProfile: function () {
      this._closePopovers();
      var oSession = this.getSession();
      this.openForm({
        id: "profileDialog", title: this.getText("profile"), icon: "sap-icon://person-placeholder", width: "32rem",
        data: { user: oSession.user, tenant: oSession.tenant, roles: oSession.roles.join(", "), displayName: oSession.displayName, email: oSession.email, language: oSession.language },
        fields: [
          { f: "user", l: "colUser", t: "info" },
          { f: "tenant", l: "colTenant", t: "info" },
          { f: "roles", l: "colRoles", t: "info" },
          { f: "displayName", l: "colDisplayName", req: true, focus: true },
          { f: "email", l: "colEmail", t: "email" },
          { f: "language", l: "colLanguage", t: "select", options: settings.LANGUAGES, labels: "language_" }
        ],
        onSubmit: function (oData) {
          return api.patch("auth/me", oData).then(function (oUser) {
            this._setUser(oUser);
            if (!settings.switchLanguage(oUser.language)) {
              MessageToast.show(this.getText("saved"));
            }
          }.bind(this));
        }.bind(this)
      });
    },

    onLanguageSelect: function (oEvent) {
      var sLanguage = oEvent.getParameter("selectedItem").getKey();
      var fnSwitch = function () { settings.switchLanguage(sLanguage); };
      if (this.getSession().localLogin) {
        api.patch("auth/me", { language: sLanguage }).then(fnSwitch, this.showError.bind(this));
      } else {
        fnSwitch();
      }
    },

    onOpenSettings: function () {
      this._closePopovers();
      this.openForm({
        id: "settingsDialog", title: this.getText("settings"), icon: "sap-icon://action-settings", width: "32rem",
        intro: this.getText("settingsHint"), sendAll: true, data: this._oSettings,
        fields: [
          { f: "theme", l: "theme", t: "select", options: settings.OPTIONS.theme, labels: "theme_" },
          { f: "density", l: "density", t: "select", options: settings.OPTIONS.density, labels: "density_" },
          { f: "startPage", l: "startPage", t: "select", options: settings.OPTIONS.startPage, labels: "nav_" },
          { f: "pollSeconds", l: "pollNotifications", t: "select", options: settings.OPTIONS.pollSeconds, labels: "poll_" }
        ],
        onSubmit: function (oData) {
          this._oSettings = settings.save(oData);
          settings.apply(this._oSettings);
          this._poll();
          MessageToast.show(this.getText("saved"));
        }.bind(this)
      });
    },

    // ── navigation ──────────────────────────────────────────────────────

    _buildNavigation: function () {
      var oSession = this.getSession();
      var aItems = [{ key: "overview", text: this.getText("nav_overview"), icon: "sap-icon://home", items: [] }];
      GROUPS.forEach(function (g) {
        var aChildren = resources.all.filter(function (r) {
          return r.group === g.key && resources.canRead(r, oSession);
        }).map(function (r) {
          return { key: r.key, text: this.getText("nav_" + r.key) };
        }, this);
        if (aChildren.length) {
          aItems.push({ key: "", text: this.getText("group_" + g.key), icon: g.icon, items: aChildren });
        }
      }, this);
      this.getModel("ui").setProperty("/navigation", aItems);
    },

    _onRouteMatched: function (oEvent) {
      var oArguments = oEvent.getParameter("arguments") || {};
      this.getModel("ui").setProperty("/navKey", oEvent.getParameter("name") === "resource" ? oArguments.resource : "overview");
    },

    onNavItemSelect: function (oEvent) {
      var sKey = oEvent.getParameter("item").getKey();
      if (!sKey) {
        return;
      }
      this._go(sKey);
      if (Device.resize.width < WIDE) {
        this.byId("toolPage").setSideExpanded(false);
      }
    },

    _go: function (sKey, sId) {
      if (sKey === "overview" || !resources.byKey(sKey)) {
        this.getRouter().navTo("overview");
      } else {
        this.getRouter().navTo("resource", { resource: sKey, id: sId });
      }
    },

    /** Open or close the navigation when the window crosses the limit. */
    _fitNavigation: function (oSize) {
      var bWide = oSize.width >= WIDE;
      if (bWide !== this._bWide) {
        this._bWide = bWide;
        this.byId("toolPage").setSideExpanded(bWide);
      }
    },

    onMenuPressed: function () {
      this.byId("toolPage").setSideExpanded(!this.byId("toolPage").getSideExpanded());
    },

    onHome: function () {
      this._go("overview");
    },

    // ── central search ──────────────────────────────────────────────────

    onSearchSuggest: function (oEvent) {
      var sQuery = (oEvent.getParameter("suggestValue") || "").trim();
      var oManager = oEvent.getSource();
      clearTimeout(this._iSuggest);
      if (sQuery.length < MIN_SEARCH) {
        this.getModel("ui").setProperty("/search", []);
        return;
      }
      this._iSuggest = setTimeout(function () {
        this._find(sQuery, 8).then(function (aHits) {
          if (aHits) {
            this.getModel("ui").setProperty("/search", aHits);
            oManager.suggest();
          }
        }.bind(this), function () { /* the search itself reports errors */ });
      }.bind(this), 250);
    },

    onSearch: function (oEvent) {
      clearTimeout(this._iSuggest);
      if (oEvent.getParameter("clearButtonPressed")) {
        this.getModel("ui").setProperty("/search", []);
        return;
      }
      var oItem = oEvent.getParameter("suggestionItem");
      if (oItem) {
        this._openHit(oItem.getKey());
        return;
      }
      var sQuery = (oEvent.getParameter("query") || "").trim();
      if (sQuery.length < MIN_SEARCH) {
        MessageToast.show(this.getText("searchTooShort", [MIN_SEARCH]));
        return;
      }
      this._find(sQuery, 50).then(function (aHits) {
        if (!aHits) {
          return;
        }
        this.getModel("ui").setProperty("/search", aHits);
        this._fragment("SearchDialog").then(function (oDialog) {
          oDialog.setTitle(this.getText("searchResults", [aHits.length, sQuery]));
          oDialog.open();
        }.bind(this));
      }.bind(this)).catch(this.showError.bind(this));
    },

    /** null if a newer search was started meanwhile. */
    _find: function (sQuery, iTop) {
      var iRequest = this._iSearch = (this._iSearch || 0) + 1;
      return api.search(sQuery, iTop).then(function (aHits) {
        if (iRequest !== this._iSearch) {
          return null;
        }
        // stored files are shown by the web console only
        return aHits.filter(function (h) { return resources.byKey(h.type); }).map(function (h) {
          var oResource = resources.byKey(h.type);
          return {
            key: h.type + "/" + h.id, title: h.title, type: this.getText("nav_" + h.type, null, true) || h.type,
            description: h.description, icon: oResource.icon
          };
        }, this);
      }.bind(this));
    },

    onSearchHitPress: function (oEvent) {
      var sKey = oEvent.getSource().getBindingContext("ui").getProperty("key");
      this._fragment("SearchDialog").then(function (oDialog) { oDialog.close(); });
      this._openHit(sKey);
    },

    onCloseSearch: function () {
      this._fragment("SearchDialog").then(function (oDialog) { oDialog.close(); });
    },

    _openHit: function (sKey) {
      var i = sKey.indexOf("/");
      this._go(sKey.slice(0, i), sKey.slice(i + 1));
    },

    // ── notifications ───────────────────────────────────────────────────

    _poll: function () {
      clearInterval(this._iPoll);
      this._loadNotifications();
      var iSeconds = Number(this._oSettings.pollSeconds);
      if (iSeconds) {
        this._iPoll = setInterval(function () {
          if (!document.hidden) {
            this._loadNotifications();
          }
        }.bind(this), iSeconds * 1000);
      }
    },

    _loadNotifications: function () {
      var oUi = this.getModel("ui");
      return api.notifications().then(function (o) {
        oUi.setProperty("/notifications", {
          unread: o.unread, error: "",
          items: o.items.map(function (n) { return notifications.toItem(n, this.getText.bind(this)); }, this)
        });
      }.bind(this), function (oError) {
        oUi.setProperty("/notifications/error", this.errorText(oError));
      }.bind(this));
    },

    onNotificationsPressed: function (oEvent) {
      this._openPopover("NotificationsPopover", oEvent.getParameter("button") || oEvent.getSource());
      this._loadNotifications();
    },

    onRefreshNotifications: function () {
      this._loadNotifications();
    },

    onMarkAllRead: function () {
      api.markRead().then(this._loadNotifications.bind(this)).catch(this.showError.bind(this));
    },

    onNotificationPress: function (oEvent) {
      var o = oEvent.getSource().getBindingContext("ui").getObject();
      this._closePopovers();
      if (!o.read) {
        api.markRead([o.id]).then(this._loadNotifications.bind(this)).catch(this.showError.bind(this));
      }
      var oResource = resources.byKey(o.targetType);
      if (oResource && resources.canRead(oResource, this.getSession())) {
        this._go(o.targetType, o.targetId);
      }
    },

    onNotificationClose: function (oEvent) {
      api.dismiss(oEvent.getSource().getBindingContext("ui").getProperty("id"))
        .then(this._loadNotifications.bind(this)).catch(this.showError.bind(this));
    },

    // ── help ────────────────────────────────────────────────────────────

    onHelp: function () {
      this._closePopovers();
      this._fragment("HelpDialog").then(function (oDialog) {
        var sKey = this.getModel("ui").getProperty("/navKey");
        var oResource = resources.byKey(sKey);
        var sTopic = "start"; // the topic of the current page
        if (oResource) {
          sTopic = { develop: "develop", operate: "operate", connect: "clients", admin: "access" }[oResource.group];
          sTopic = { metadata: "metadata", dataTables: "clients", tenants: "tenants" }[sKey] || sTopic;
        }
        this.getModel("ui").setProperty("/helpTopics", HELP_TOPICS.map(function (s) {
          return { key: s, title: this.getText("help_" + s), text: this.getText("help_" + s + "_text") };
        }, this));
        this._showTopic(sTopic);
        oDialog.open();
      }.bind(this));
    },

    onHelpTopic: function (oEvent) {
      this._showTopic(oEvent.getParameter("listItem").getBindingContext("ui").getProperty("key"));
    },

    _showTopic: function (sKey) {
      var oUi = this.getModel("ui");
      oUi.getProperty("/helpTopics").forEach(function (o, i) {
        oUi.setProperty("/helpTopics/" + i + "/selected", o.key === sKey);
        if (o.key === sKey) {
          oUi.setProperty("/helpTopic", o);
        }
      });
    },

    onCloseHelp: function () {
      this._fragment("HelpDialog").then(function (oDialog) { oDialog.close(); });
    },

    // ── fragments ───────────────────────────────────────────────────────

    /** Load once, on first use. */
    _fragment: function (sName) {
      if (!this._mFragments[sName]) {
        this._mFragments[sName] = Fragment.load({ id: this.getView().getId(), name: "uim.agentry.fragment." + sName, controller: this })
          .then(function (oControl) {
            this.getView().addDependent(oControl);
            return oControl;
          }.bind(this));
      }
      return this._mFragments[sName];
    },

    _openPopover: function (sName, oOpener) {
      this._fragment(sName).then(function (oPopover) {
        if (oPopover.isOpen()) {
          oPopover.close();
        } else {
          oPopover.openBy(oOpener);
        }
      });
    },

    _closePopovers: function () {
      ["UserMenu", "NotificationsPopover"].forEach(function (s) {
        if (this._mFragments[s]) {
          this._mFragments[s].then(function (oPopover) { oPopover.close(); });
        }
      }, this);
    }
  });
});
