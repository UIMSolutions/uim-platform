/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Notebooks (Develop; others' notebooks: Manage). The path is unique in the
/// workspace; a changed source increments the revision. A notebook used by
/// jobs cannot be deleted or moved.
module uim.platform.databricks.application.usecases.notebooks;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageNotebooksUseCase : OwnedResourceInteractor!(Notebook, NotebookId, NotebookInput), IManageNotebooks {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(Notebook, NotebookId) store() {
    return repos.notebooks;
  }

  protected override string term() {
    return "notebook";
  }

  protected override string eventPrefix() {
    return "notebook";
  }

  protected override NotebookInput toInput(const Notebook e) {
    return NotebookInput(e.workspaceId.value, e.path, e.name, e.description, cast(string) e.language,
      cast(string) e.format, e.content);
  }

  protected override void fromInput(TenantId t, ref Notebook e, NotebookInput i, bool creating, const Caller caller) {
    e.workspaceId = workspaceOf(t, i.workspaceId).id;
    e.path = i.path.strip;
    e.name = i.name.strip.length ? i.name.strip : pathLeaf(e.path);
    e.description = i.description.strip;
    e.language = parseDomainEnumOr!NotebookLanguage(i.language, NotebookLanguage.python, "language");
    e.format = parseDomainEnumOr!NotebookFormat(i.format, NotebookFormat.source, "format");
    e.content = i.content;
  }

  protected override void check(TenantId t, const Notebook e) {
    e.validate(policy.maxNotebookBytes);
  }

  protected override void beforeSave(TenantId t, ref Notebook e, bool creating, const string[] changed, const Caller caller) {
    auto path = e.path;
    if (taken(t, e, (const Notebook o) => o.path == path))
      throw DbxException.ruleViolation("rule.pathExists", e.path, e.workspaceId.value);
    if (creating)
      return;
    if (changed.canFind("path")) {
      auto old = repos.notebooks.findById(t, e.id).path;
      auto jobs = jobsUsing(t, e.workspaceId, old);
      if (jobs > 0)
        throw DbxException.ruleViolation("rule.notebookInUse", old, jobs.to!string);
    }
    if (changed.canFind("content"))
      e.revision++;
  }

  protected override Json beforeRemove(TenantId t, const Notebook e, const Caller caller) {
    auto jobs = jobsUsing(t, e.workspaceId, e.path);
    if (jobs > 0)
      throw DbxException.ruleViolation("rule.notebookInUse", e.path, jobs.to!string);
    return Json.emptyObject;
  }

  protected size_t jobsUsing(TenantId t, WorkspaceId workspace, string path) {
    return repos.jobs.findByReference(t, "workspaceId", workspace.value)
      .count!(j => j.taskType == JobTaskType.notebook && j.notebookPath == path);
  }
}
