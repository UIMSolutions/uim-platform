/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A notebook in the workspace file tree (Python, Scala, R or SQL source).
/// The path is unique within the workspace; every change of the source
/// increments the revision.
module uim.platform.databricks.domain.entities.notebook;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct Notebook {
  mixin TenantEntity!NotebookId;

  WorkspaceId workspaceId;
  string path; /// "/Repos/etl/ingest"
  string name; /// "" = last segment of the path
  string description;
  NotebookLanguage language = NotebookLanguage.python;
  NotebookFormat format = NotebookFormat.source;
  string content; /// the source (plain text)
  int revision = 1;

  void validate(size_t maxContentBytes = 1024 * 1024) const {
    requireId(id.value, "id");
    requireId(workspaceId.value, "workspaceId");
    requireText(path, "path");
    requireWorkspacePath(path, "path");
    requireMaxLength(name, 256, "name");
    requireMaxLength(description, 2000, "description");
    if (content.length > maxContentBytes)
      throw DbxException.invalid("error.contentTooLarge", maxContentBytes.to!string);
  }
}

///
unittest {
  Notebook n;
  n.id = NotebookId("n1");
  n.workspaceId = WorkspaceId("w");
  n.path = "Repos/etl";
  assert(failsWith(DbxErrorKind.invalid, () { n.validate(); }));
  n.path = "/Repos/etl/ingest";
  n.content = "print('hello')";
  n.validate();
  assert(failsWith(DbxErrorKind.invalid, () { n.validate(4); }));
}
