sap.ui.define([
  "uim/solutionlifecycle/controller/BaseController",
  "sap/ui/core/Fragment",
  "sap/m/MessageToast",
  "uim/solutionlifecycle/model/session",
  "uim/solutionlifecycle/model/settings",
  "uim/solutionlifecycle/model/notifications",
  "uim/solutionlifecycle/model/models"
], function (BaseController, Fragment, MessageToast, session, settings, notifications, models) {
  "use strict";

  var SEARCH_DELAY = 250;
  var SUGGESTIONS = 8;
  var RESULTS = 50;
  var FOLLOW_MS = 3000; // while operations run

  /**
   * The shell: ShellBar (menu, home, central search, notifications, help,
   * user menu) and the side navigation around the pages. The user menu has
   * the profile, the settings of this browser, the language (en, de), the
   * password and the sign-out.
   */
  return BaseController.extend("uim.solutionlifecycle.controller.App", {
    onInit: function () {
      this.getView().addStyleClass(settings.densityClass(this.getModel("view").getProperty("/settings/density"),
        this.getOwnerComponent().getModel("device").getProperty("/support/touch")));
      // resolved via the module path, so the logo also shows when the app runs inside a test page
      this.byId("shellBar").setHomeIcon(sap.ui.require.toUrl("uim/solutionlifecycle/css/logo.svg"));
      this.getRouter().attachRouteMatched(this.onRouteMatched, this);
      this._searchRequest = 0;
      var bus = this.getOwnerComponent().getEventBus();
      bus.subscribe("operations", "started", this.checkOperations, this);
      bus.subscribe("operations", "open", function (channel, name, data) { this.showOperation(data.id); }, this);
    },

    onExit: function () {
      this.stopPolling();
      window.clearTimeout(this._follow);
    },

    /** First page: notifications and version; then the polling of the settings. */
    onRouteMatched: function () {
      this.checkOperations();
      if (this._started) {
        return;
      }
      this._started = true;
      this.loadNotifications();
      this.startPolling();
      session.get("/health").then(function (health) {
        this.getModel("view").setProperty("/version", health.version || "");
      }.bind(this), function () { /* mock server */ });
    },

    onAvatarPressed: function (event) {
      this.openPopover("_userMenu", "UserMenu", event.getParameter("avatar") || event.getSource());
    },

    onMenuPressed: function () {
      var page = this.byId("toolPage");
      page.setSideExpanded(!page.getSideExpanded());
    },

    onNavItemSelect: function (event) {
      var key = event.getParameter("item").getKey();
      if (key === "help") {
        this.onHelp();
        return;
      }
      this.getRouter().navTo(key);
    },

    // ── running operations ────────────────────────────────────────────────
    /**
     * Follow the running operations of the tenant: while there are any,
     * their state is read every few seconds, and the shown page re-reads its
     * data when something moved. Stops by itself when all have ended.
     */
    checkOperations: function () {
      window.clearTimeout(this._follow);
      var url = this.serviceUrl() + "MtaOperations?$filter=active%20eq%20true&$select=id,status,progressPercent&$orderby=id&$top=100";
      return session.get(url, this.token()).then(function (r) {
        var rows = r.value || [];
        var state = rows.map(function (o) { return o.id + ":" + o.status + ":" + o.progressPercent; }).join("|");
        var before = this._operations;
        this._operations = state;
        if (before !== undefined && before !== state) {
          this.publish("progress");
          this.refreshOperation();
          if (rows.length < before.split("|").filter(Boolean).length) {
            this.loadNotifications(); // one has ended
          }
        }
        window.clearTimeout(this._follow);
        if (rows.length) {
          this._follow = window.setTimeout(this.checkOperations.bind(this), FOLLOW_MS);
        }
      }.bind(this), function () { /* offline or signed out: the next page or operation tries again */ });
    },

    /** The dialog with the progress and the log of an operation. */
    showOperation: function (id) {
      return this.fragment("_operationDialog", "OperationDialog").then(function (dialog) {
        dialog.bindElement({ path: models.entityPath("MtaOperations", id), parameters: { $$groupId: "$direct" } });
        dialog.open();
      });
    },

    refreshOperation: function () {
      if (this._operationDialog) {
        this._operationDialog.then(function (dialog) {
          if (dialog.isOpen() && dialog.getElementBinding()) {
            dialog.getElementBinding().refresh();
          }
        });
      }
    },

    onAbortOperation: function (event) {
      var o = event.getSource().getBindingContext();
      var id = o.getProperty("id");
      this.confirm("confirmAbort", [o.getProperty("mtaId")]).then(function () {
        return this.invokeAction("AbortOperation", { id: id }).then(function () {
          this.toast("operationAborted");
          this.publish("progress");
          this.refreshOperation();
          this.checkOperations();
        }.bind(this), this.showError.bind(this));
      }.bind(this));
    },

    onCloseOperation: function () {
      this.close("_operationDialog");
    },

    // ── fragments of the shell ────────────────────────────────────────────
    /** Load a fragment once (kept in this[field]) and resolve with it. */
    fragment: function (field, name) {
      if (!this[field]) {
        this[field] = Fragment.load({ id: this.getView().getId(), name: "uim.solutionlifecycle.fragment." + name, controller: this })
          .then(function (control) {
            this.getView().addDependent(control);
            return control;
          }.bind(this));
      }
      return this[field];
    },

    openPopover: function (field, name, source) {
      return this.fragment(field, name).then(function (popover) {
        if (popover.isOpen()) {
          popover.close();
        } else {
          popover.openBy(source);
        }
        return popover;
      });
    },

    close: function (field) {
      if (this[field]) {
        this[field].then(function (control) { control.close(); });
      }
    },

    // ── central search ────────────────────────────────────────────────────
    /** Suggestions while typing (debounced); an empty term clears them. */
    onSearchSuggest: function (event) {
      var term = (event.getParameter("suggestValue") || "").trim();
      window.clearTimeout(this._searchTimer);
      if (term.length < 2) {
        this.getModel("view").setProperty("/search/hits", []);
        return;
      }
      this._searchTimer = window.setTimeout(function () {
        this.searchFor(term, SUGGESTIONS).then(function () {
          this.byId("searchManager").suggest(true);
        }.bind(this));
      }.bind(this), SEARCH_DELAY);
    },

    /** Hits of the backend (solutions, archives, operations, subscriptions; users, roles and tenants for administrators). */
    searchFor: function (term, top) {
      var request = ++this._searchRequest;
      var view = this.getModel("view");
      view.setProperty("/search/busy", true);
      return session.get(this.apiRoot() + "/search?q=" + encodeURIComponent(term) + "&top=" + top, this.token())
        .then(function (r) {
          if (request !== this._searchRequest) {
            return view.getProperty("/search/hits"); // a newer search is on its way
          }
          var hits = (r.resources || []).map(function (h) {
            return Object.assign({}, h, { key: h.type + ":" + h.id, icon: this.formatter.icon(h.type),
              description: this.hitDescription(h.description),
              typeText: this.hitTypeText(h.type) + (h.description ? " · " + this.hitDescription(h.description) : "") });
          }.bind(this));
          view.setProperty("/search/term", term);
          view.setProperty("/search/hits", hits);
          return hits;
        }.bind(this), function (error) {
          view.setProperty("/search/hits", []);
          if (error.status === 401) {
            this.showError(error);
          }
          return [];
        }.bind(this)).finally(function () {
          view.setProperty("/search/busy", false);
        });
    },

    /** "deploy · finished · dana" → "Deployment · Beendet · dana": the states in the UI language. */
    hitDescription: function (text) {
      return String(text || "").split(" · ").map(function (part) { return this.formatter.enumText.call(this, part); }, this).join(" · ");
    },

    /** A chosen suggestion opens its object; Enter shows all hits (one hit: opens it). */
    onSearch: function (event) {
      var item = event.getParameter("suggestionItem");
      if (item) {
        this.openHitKey(item.getKey());
        return;
      }
      var term = (event.getParameter("query") || "").trim();
      if (event.getParameter("clearButtonPressed") || !term) {
        this.getModel("view").setProperty("/search/hits", []);
        return;
      }
      this.searchFor(term, RESULTS).then(function (hits) {
        if (hits.length === 1) {
          this.openHit(hits[0]);
          return;
        }
        this.fragment("_searchDialog", "SearchDialog").then(function (dialog) { dialog.open(); });
      }.bind(this));
    },

    /** "Solution", "Vorgang" … */
    hitTypeText: function (type) {
      return this.formatter.enumText.call(this, "hit_" + type);
    },

    onSearchHit: function (event) {
      var item = event.getParameter("listItem") || event.getSource();
      this.close("_searchDialog");
      this.openHit(item.getBindingContext("view").getObject());
    },

    onCloseSearch: function () {
      this.close("_searchDialog");
    },

    openHitKey: function (key) {
      var hits = this.getModel("view").getProperty("/search/hits") || [];
      var hit = hits.filter(function (h) { return h.key === key; })[0];
      if (hit) {
        this.openHit(hit);
      }
    },

    /** Navigate to a search hit (or a notification target). */
    openHit: function (hit) {
      this.openTarget(hit.type, hit.id);
    },

    // ── notifications ─────────────────────────────────────────────────────
    onNotificationsPressed: function (event) {
      var source = event.getParameter("button") || event.getSource();
      this.loadNotifications();
      this.openPopover("_notifications", "NotificationsPopover", source);
    },

    /** Read the notifications of the caller (computed by the backend, in the UI language) and mark the read ones. */
    loadNotifications: function () {
      var view = this.getModel("view");
      var read = notifications.readIds(this.userKey());
      return session.get(this.apiRoot() + "/notifications", this.token()).then(function (r) {
        var rows = r.resources || [];
        notifications.prune(this.userKey(), rows.map(function (n) { return n.id; }));
        var items = notifications.decorate(rows, read, this.formatter);
        var previous = view.getProperty("/notifications");
        var known = (previous.items || []).map(function (n) { return n.id; });
        var fresh = items.filter(function (n) { return !n.read && known.indexOf(n.id) < 0; });
        view.setProperty("/notifications", { items: items, unread: notifications.unread(items), loaded: true, error: "" });
        if (previous.loaded && fresh.length) {
          MessageToast.show(this.text("newNotifications", [fresh.length]));
        }
      }.bind(this), function (error) {
        view.setProperty("/notifications/error", error.message || this.text("unknownError"));
        if (error.status === 401) {
          this.stopPolling();
        }
      }.bind(this));
    },

    startPolling: function () {
      this.stopPolling();
      var seconds = Number(this.getModel("view").getProperty("/settings/pollSeconds"));
      if (seconds > 0) {
        this._poll = window.setInterval(this.loadNotifications.bind(this), seconds * 1000);
      }
    },

    stopPolling: function () {
      if (this._poll) {
        window.clearInterval(this._poll);
        this._poll = null;
      }
    },

    /** "tenant/user": the read state is kept per user and browser. */
    userKey: function () {
      var s = this.getModel("session");
      return (s.getProperty("/tenant") || "default") + "/" + (s.getProperty("/user") || "anonymous");
    },

    setRead: function (ids, read) {
      notifications.mark(this.userKey(), ids, read);
      var view = this.getModel("view");
      var items = view.getProperty("/notifications/items").map(function (n) {
        return ids.indexOf(n.id) >= 0 ? Object.assign({}, n, { read: read }) : n;
      });
      view.setProperty("/notifications/items", items);
      view.setProperty("/notifications/unread", notifications.unread(items));
    },

    onNotificationPress: function (event) {
      var n = event.getSource().getBindingContext("view").getObject();
      this.setRead([n.id], true);
      this.close("_notifications");
      if (n.targetType) {
        this.openTarget(n.targetType, n.targetId);
      }
    },

    /** The close button of an item marks it as read (it stays in the list until its cause is gone). */
    onNotificationClose: function (event) {
      var n = event.getSource().getBindingContext("view").getObject();
      this.setRead([n.id], !n.read);
    },

    onMarkAllRead: function () {
      var items = this.getModel("view").getProperty("/notifications/items");
      this.setRead(items.map(function (n) { return n.id; }), true);
    },

    onRefreshNotifications: function () {
      this.loadNotifications();
    },

    // ── help ──────────────────────────────────────────────────────────────
    /** Help dialog on the topic of the current page. */
    onHelp: function () {
      this.close("_userMenu");
      var view = this.getModel("view");
      var tab = view.getProperty("/tab");
      var topic = { overview: "start", solutions: "solutions", solution: "solutions", archives: "archives",
        operations: "operations", subscriptions: "subscriptions",
        admin: tab === "tenants" ? "tenants" : "admin" }[view.getProperty("/page")];
      view.setProperty("/helpTopic", topic || "start");
      this.fragment("_helpDialog", "HelpDialog").then(function (dialog) { dialog.open(); });
    },

    onCloseHelp: function () {
      this.close("_helpDialog");
    },

    // ── user menu: profile, settings, language, password, sign-out ────────
    onCloseUserMenu: function () {
      this.close("_userMenu");
    },

    onLogout: function () {
      this.stopPolling();
      this.getOwnerComponent().logout();
    },

    /** Language: kept in the profile (built-in login) and for the next start; reloads the app. */
    onLanguageSelect: function (event) {
      var language = event.getParameter("item").getKey();
      var s = this.getModel("session");
      if (language === session.currentLanguage()) {
        return; // the binding has already written the key into the session model; compare with the running UI
      }
      var save = s.getProperty("/loginRequired") && s.getProperty("/authenticated")
        ? session.updateProfile(this.token(), { language: language }) : Promise.resolve();
      save.then(function () {
        session.switchLanguage(language);
      }, this.showError.bind(this));
    },

    onEditProfile: function () {
      this.close("_userMenu");
      var s = this.getModel("session");
      this.getModel("view").setProperty("/profile", {
        displayName: s.getProperty("/displayName"), email: s.getProperty("/email"), language: s.getProperty("/language")
      });
      this.fragment("_profileDialog", "ProfileDialog").then(function (dialog) { dialog.open(); });
    },

    onSaveProfile: function () {
      var p = this.getModel("view").getProperty("/profile");
      session.updateProfile(this.token(), p).then(function (user) {
        var s = this.getModel("session");
        s.setProperty("/displayName", user.displayName);
        s.setProperty("/initials", session.initials(user.displayName || user.id));
        s.setProperty("/email", user.email);
        this.close("_profileDialog");
        this.toast("profileSaved");
        session.switchLanguage(user.language);
      }.bind(this), this.showError.bind(this));
    },

    onCloseProfile: function () {
      this.close("_profileDialog");
    },

    onChangePassword: function () {
      this.close("_userMenu");
      this.getModel("view").setProperty("/password", { current: "", next: "", repeat: "" });
      this.fragment("_passwordDialog", "PasswordDialog").then(function (dialog) { dialog.open(); });
    },

    onSavePassword: function () {
      var p = this.getModel("view").getProperty("/password");
      if (!p.current || !p.next) {
        this.toast("requiredMissing");
        return;
      }
      if (p.next !== p.repeat) {
        this.toast("passwordMismatch");
        return;
      }
      session.changePassword(this.token(), p.current, p.next).then(function () {
        this.close("_passwordDialog");
        this.toast("passwordChanged");
      }.bind(this), this.showError.bind(this));
    },

    onClosePassword: function () {
      this.close("_passwordDialog");
    },

    onOpenSettings: function () {
      this.close("_userMenu");
      var view = this.getModel("view");
      this._settingsBefore = Object.assign({}, view.getProperty("/settings"));
      this.fragment("_settingsDialog", "SettingsDialog").then(function (dialog) { dialog.open(); });
    },

    /** Preview the theme and density while the dialog is open. */
    onSettingsChange: function () {
      var view = this.getModel("view");
      var value = settings.apply(view.getProperty("/settings"));
      this.applyDensity(value.density);
    },

    onSaveSettings: function () {
      var view = this.getModel("view");
      var value = settings.save(view.getProperty("/settings"));
      view.setProperty("/settings", value);
      this.applyDensity(value.density);
      this.startPolling();
      this._settingsBefore = null;
      this.close("_settingsDialog");
      this.toast("settingsSaved");
    },

    onResetSettings: function () {
      this.getModel("view").setProperty("/settings", Object.assign({}, settings.DEFAULTS));
      this.onSettingsChange();
    },

    onSettingsEscape: function (promise) {
      this.onCloseSettings();
      promise.resolve();
    },

    /** Cancel restores the settings from before the dialog. */
    onCloseSettings: function () {
      if (this._settingsBefore) {
        this.getModel("view").setProperty("/settings", this._settingsBefore);
        this.applyDensity(settings.apply(this._settingsBefore).density);
        this._settingsBefore = null;
      }
      this.close("_settingsDialog");
    },

    applyDensity: function (density) {
      var view = this.getView();
      view.removeStyleClass("sapUiSizeCompact");
      view.removeStyleClass("sapUiSizeCozy");
      view.addStyleClass(settings.densityClass(density, this.getOwnerComponent().getModel("device")
        .getProperty("/support/touch")));
    }
  });
});
