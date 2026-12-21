sap.ui.define([
  "uim/abap/controller/BaseController",
  "uim/abap/model/models",
  "uim/abap/model/session",
  "sap/m/MessageBox"
], function (BaseController, models, session, MessageBox) {
  "use strict";

  /**
   * One ABAP program: the source in an ABAP code editor (Develop saves),
   * the syntax check and the compilation (Compile; unsaved changes are
   * saved first), the diagnostics of the last run (a press jumps to the
   * line), the intermediate code, the jobs of the program and its
   * attributes.
   */
  return BaseController.extend("uim.abap.controller.ProgramDetail", {
    onInit: function () {
      this.attachPage("program", "programTitle", "source", function (tab, args) {
        var path = models.entityPath("Programs", args.id);
        var view = this.getModel("view");
        if (this._path !== path) {
          view.setProperty("/editor", { source: "", dirty: false, cursor: "" });
          view.setProperty("/job", null);
          view.setProperty("/diagnostics", []);
          view.setProperty("/programJobs", []);
          this._jobId = "";
        }
        this._id = args.id;
        this._path = path;
        this.getView().bindElement({
          path: path,
          parameters: { $select: "sourceCode,lastJobId,language,createdAt,createdBy,updatedAt,updatedBy" },
          events: {
            dataReceived: function (event) {
              if (event.getParameter("error")) {
                this.showError(event.getParameter("error"));
              }
              this.takeOver();
            }.bind(this)
          }
        });
        this.takeOver();
        this.loadJobs();
      }, "programs");
      var editor = this.byId("sourceEditor");
      editor.addEventDelegate({
        onAfterRendering: function () {
          var ace = editor.getInternalEditorInstance && editor.getInternalEditorInstance();
          if (ace && !this._cursorHooked) {
            this._cursorHooked = true;
            ace.selection.on("changeCursor", function () {
              var p = ace.getCursorPosition();
              this.getModel("view").setProperty("/editor/cursor", this.text("position", [p.row + 1, p.column + 1]));
            }.bind(this));
          }
        }.bind(this)
      });
      // Ctrl+S saves, Ctrl+F2 checks, Ctrl+F3 compiles (like the ABAP Editor)
      document.addEventListener("keydown", function (e) {
        if (this.getModel("view").getProperty("/page") !== "program" || !(e.ctrlKey || e.metaKey)) {
          return;
        }
        var session_ = this.getModel("session");
        if ((e.key === "s" || e.key === "S") && session_.getProperty("/canDevelop")) {
          e.preventDefault();
          this.onSaveSource();
        } else if (e.key === "F2" && session_.getProperty("/canCompile")) {
          e.preventDefault();
          this.onCheck();
        } else if (e.key === "F3" && session_.getProperty("/canCompile")) {
          e.preventDefault();
          this.onCompile();
        }
      }.bind(this));
    },

    /** The loaded program: shell title, the source (unless edited) and its last job. */
    takeOver: function () {
      var context = this.getView().getBindingContext();
      if (!context) {
        return;
      }
      context.requestObject().then(function (p) {
        if (!p) {
          return;
        }
        var view = this.getModel("view");
        view.setProperty("/pageTitle", p.name);
        if (!view.getProperty("/editor/dirty")) {
          view.setProperty("/editor/source", p.sourceCode || "");
        }
        if (p.lastJobId && p.lastJobId !== this._jobId) {
          this.loadJob(p.lastJobId);
        }
      }.bind(this)).catch(function () { /* shown by dataReceived */ });
    },

    /** A job through the REST API (diagnostics in the UI language). */
    loadJob: function (id) {
      this._jobId = id;
      return session.get(this.apiRoot() + "/jobs/" + encodeURIComponent(id), this.token()).then(function (job) {
        this.showJob(job);
      }.bind(this), function () { /* removed by the housekeeping */ });
    },

    showJob: function (job) {
      var view = this.getModel("view");
      this._jobId = job.id;
      view.setProperty("/job", job);
      view.setProperty("/diagnostics", models.diagnostics(job.diagnostics));
    },

    loadJobs: function () {
      var view = this.getModel("view");
      session.get(this.apiRoot() + "/programs/" + encodeURIComponent(this._id) + "/jobs?$top=50", this.token())
        .then(function (r) {
          view.setProperty("/programJobs", r.resources || []);
        }, function () {
          view.setProperty("/programJobs", []);
        });
    },

    refreshAll: function () {
      BaseController.prototype.refreshAll.apply(this, arguments);
      if (this._id) {
        this.loadJobs();
      }
    },

    current: function () {
      var context = this.getView().getBindingContext();
      return context ? context.getObject() : null;
    },

    /** "12 statements, 80 tokens, 0.4 ms — 19 Dec 2026, 18:58" */
    jobSummary: function (pattern, statements, tokens, micros, startedAt) {
      return this.formatText(pattern, statements || 0, tokens || 0, this.formatter.duration(micros),
        this.formatter.dateTime(startedAt));
    },

    onDetailTab: function (event) {
      this.getRouter().navTo("program", { id: this._id, tab: event.getParameter("key") }, true);
    },

    onSourceChange: function () {
      this.getModel("view").setProperty("/editor/dirty", true);
    },

    onRefreshDetail: function () {
      var refresh = function () {
        this.getModel("view").setProperty("/editor/dirty", false);
        this.getView().getElementBinding().refresh();
        this.loadJobs();
      }.bind(this);
      if (this.getModel("view").getProperty("/editor/dirty")) {
        this.confirm("confirmDiscard").then(refresh);
      } else {
        refresh();
      }
    },

    /** Save the edited source (Develop); resolves when saved (at once if nothing changed). */
    saveSource: function () {
      var view = this.getModel("view");
      if (!view.getProperty("/editor/dirty") || !this.getModel("session").getProperty("/canDevelop")) {
        return Promise.resolve();
      }
      this.setBusy(true);
      return this.patchEntity("Programs", this._id, { sourceCode: view.getProperty("/editor/source") })
        .then(function () {
          view.setProperty("/editor/dirty", false);
          this.toast("sourceSaved");
          this.getView().getElementBinding().refresh();
        }.bind(this)).finally(function () {
          this.setBusy(false);
        }.bind(this));
    },

    onSaveSource: function () {
      this.saveSource().catch(this.showError.bind(this));
    },

    run: function (checkOnly) {
      var name = (this.current() || {}).name || this._id;
      return this.saveSource().then(function () {
        return this.compileProgram(this._id, checkOnly);
      }.bind(this)).then(function (job) {
        this.showJob(job);
        this.loadJobs();
        this.toast(job.status === "succeeded" ? "compileSucceeded" : "compileFailed", [name, job.errors, job.warnings]);
        if (job.errors > 0 || job.warnings > 0) {
          this.getRouter().navTo("program", { id: this._id, tab: "diagnostics" }, true);
        }
      }.bind(this)).catch(this.showError.bind(this));
    },

    onCheck: function () {
      this.run(true);
    },

    onCompile: function () {
      this.run(false);
    },

    /** Jump to the position of a diagnostic in the editor. */
    gotoDiagnostic: function (d) {
      if (!d) {
        return;
      }
      this.getRouter().navTo("program", { id: this._id, tab: "source" }, true);
      var editor = this.byId("sourceEditor");
      window.setTimeout(function () {
        var ace = editor.getInternalEditorInstance && editor.getInternalEditorInstance();
        if (ace) {
          ace.gotoLine(d.line || 1, Math.max(0, (d.column || 1) - 1), true);
          ace.focus();
        }
      }, 50);
    },

    onDiagnosticPress: function (event) {
      this.gotoDiagnostic(event.getParameter("listItem").getBindingContext("view").getObject());
    },

    onDiagnosticLink: function (event) {
      this.gotoDiagnostic(event.getSource().getBindingContext("view").getObject());
    },

    onOpenJob: function (event) {
      var row = event.getParameter("listItem").getBindingContext("view").getObject();
      this.getRouter().navTo("job", { id: row.id });
    },

    onEditProgram: function () {
      this.editEntity("program", this._path);
    },

    onDownload: function () {
      var p = this.current();
      if (p) {
        this.downloadSource(p.id, p.name);
      }
    },

    onDeleteProgram: function () {
      var p = this.current();
      if (!p) {
        return;
      }
      this.confirm("confirmDeleteProgram", [p.name]).then(function () {
        this.getView().getBindingContext().delete().then(function () {
          this.getModel("view").setProperty("/editor/dirty", false);
          this.toast("deleted");
          this.getRouter().navTo("programs", {}, true);
        }.bind(this), function (error) {
          MessageBox.error(error.message);
        });
      }.bind(this));
    }
  });
});
