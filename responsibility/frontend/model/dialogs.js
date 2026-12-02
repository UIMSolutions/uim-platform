sap.ui.define([
  "uim/responsibility/model/models"
], function (models) {
  "use strict";

  /** Strip empty optional values so the backend applies its defaults. */
  function compact(object) {
    var result = {};
    Object.keys(object).forEach(function (key) {
      var v = object[key];
      if (v !== "" && v !== null && v !== undefined && !(Array.isArray(v) && v.length === 0)) {
        result[key] = v;
      }
    });
    return result;
  }

  function without(object, names) {
    var result = Object.assign({}, object);
    names.forEach(function (n) { delete result[n]; });
    return result;
  }

  function numbers(p, names) {
    names.forEach(function (n) { p[n] = Number(p[n]) || 0; });
    return p;
  }

  /**
   * A maintained resource: create with a compact payload (POST), change
   * with every editable member (PATCH) — empty texts clear optional values.
   * immutable: members that are sent on create only.
   */
  function resource(fragment, set, required, transform, immutable) {
    return {
      fragment: fragment, set: set, required: required,
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var p = without(f, ["edit"]);
        if (transform) {
          p = transform(p);
        }
        if (!f.edit) {
          return compact(p);
        }
        return without(p, ["id"].concat(immutable || []));
      }
    };
  }

  /** An unbound action with the id of the selected row and the form members. */
  function action(fragment, name, required, doneText, transform) {
    return {
      fragment: fragment, action: name, required: required, doneText: doneText,
      payload: function (f) {
        var p = compact(without(f, ["edit", "name"]));
        return transform ? transform(p) : p;
      }
    };
  }

  /**
   * Dialog key → fragment, target (set = create via POST, patch = PATCH of
   * the entity with that key, action = unbound OData action), required form
   * fields and payload builder.
   */
  return {
    workspace: resource("WorkspaceDialog", "Workspaces", ["id", "name", "region"], null, ["status"]),
    cluster: resource("ClusterDialog", "Clusters", ["workspaceId", "name", "sparkVersion", "nodeType"], function (p) {
      p.tags = models.list(p.tags);
      return numbers(p, ["numWorkers", "autoscaleMinWorkers", "autoscaleMaxWorkers", "autoTerminationMinutes"]);
    }, ["workspaceId"]),
    warehouse: resource("WarehouseDialog", "Warehouses", ["workspaceId", "name"], function (p) {
      p.tags = models.list(p.tags);
      return numbers(p, ["minClusters", "maxClusters", "autoStopMinutes"]);
    }, ["workspaceId"]),
    notebook: resource("NotebookDialog", "Notebooks", ["workspaceId", "path"], null, ["workspaceId"]),
    job: resource("JobDialog", "Jobs", ["workspaceId", "name"], function (p) {
      return numbers(p, ["maxRetries", "retryIntervalSeconds", "timeoutSeconds", "maxConcurrentRuns"]);
    }, ["workspaceId"]),
    table: resource("TableDialog", "Tables", ["workspaceId", "tableName"], function (p) {
      p.columns = models.lines(p.columns);
      return p;
    }, ["workspaceId", "catalogName", "schemaName", "tableName", "tableType"]),
    dataProduct: resource("DataProductDialog", "DataProducts", ["workspaceId", "name"], function (p) {
      p.tags = models.list(p.tags);
      return p;
    }, ["workspaceId"]),
    experiment: resource("ExperimentDialog", "Experiments", ["workspaceId", "name"], function (p) {
      p.tags = models.list(p.tags);
      return p;
    }, ["workspaceId"]),
    model: resource("ModelDialog", "Models", ["workspaceId", "name"], function (p) {
      p.tags = models.list(p.tags);
      return p;
    }, ["workspaceId"]),
    resize: action("ResizeDialog", "ResizeCluster", ["id", "numWorkers"], "clusterResized", function (p) {
      p.numWorkers = Number(p.numWorkers) || 0;
      return p;
    }),
    runJob: action("RunJobDialog", "RunJob", ["id"], "runStarted"),
    version: action("VersionDialog", "RegisterModelVersion", ["id"], "versionRegistered"),
    role: resource("RoleDialog", "Roles", ["id", "name", "scopes"], function (p) {
      p.scopes = models.list(p.scopes);
      return p;
    }),
    user: { fragment: "UserDialog", set: "Users", required: ["id"],
      patch: function (f) { return f.edit ? f.id : ""; },
      payload: function (f) {
        var result = { displayName: f.displayName, email: f.email, language: f.language, roles: models.list(f.roles),
          locked: !!f.locked };
        if (f.password) {
          result.password = f.password;
        }
        return f.edit ? result : compact(Object.assign(result, { id: f.id, password: f.password }));
      } }
  };
});
