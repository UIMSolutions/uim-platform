sap.ui.define([], function () {
  "use strict";

  /**
   * Read state of the notifications. The backend computes the
   * notifications (failed, running and finished operations, available
   * updates, quotas, changes of others, locked users …) with stable ids;
   * which of them the user has read is kept in localStorage per tenant and user. Ids no longer delivered are
   * forgotten so the list does not grow.
   */
  var PREFIX = "uim.solutionlifecycle.read.";
  var MAX_IDS = 500;
  var PRIORITY_ORDER = { high: 0, medium: 1, low: 2 };

  function rank(priority) {
    return priority in PRIORITY_ORDER ? PRIORITY_ORDER[priority] : 3;
  }

  function load(user) {
    try {
      var ids = JSON.parse(window.localStorage.getItem(PREFIX + user) || "[]");
      return Array.isArray(ids) ? ids : [];
    } catch (e) {
      return [];
    }
  }

  function save(user, ids) {
    try {
      window.localStorage.setItem(PREFIX + user, JSON.stringify(ids.slice(-MAX_IDS)));
    } catch (e) { /* private mode: this page only */ }
  }

  return {
    readIds: load,

    /** Mark ids as read (true) or unread (false). */
    mark: function (user, ids, read) {
      var current = load(user).filter(function (id) { return ids.indexOf(id) < 0; });
      save(user, read ? current.concat(ids) : current);
    },

    /** Keep only the read ids that are still delivered. */
    prune: function (user, deliveredIds) {
      save(user, load(user).filter(function (id) { return deliveredIds.indexOf(id) >= 0; }));
    },

    /**
     * Rows for the NotificationList: read flag, NotificationListItem priority
     * (High, Medium, Low), icon; unread first, then by priority and time.
     */
    decorate: function (rows, readIds, formatter) {
      return rows.map(function (n) {
        return Object.assign({}, n, {
          read: readIds.indexOf(n.id) >= 0,
          uiPriority: n.priority === "high" ? "High" : n.priority === "medium" ? "Medium" : "None",
          icon: formatter && formatter.icon ? formatter.icon(n.kind) : ""
        });
      }).sort(function (a, b) {
        if (a.read !== b.read) {
          return a.read ? 1 : -1;
        }
        var p = rank(a.priority) - rank(b.priority);
        if (p) {
          return p;
        }
        return String(b.createdAt || "").localeCompare(String(a.createdAt || ""));
      });
    },

    unread: function (items) {
      return items.filter(function (n) { return !n.read; }).length;
    }
  };
});
