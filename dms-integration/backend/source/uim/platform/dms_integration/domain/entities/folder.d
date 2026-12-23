/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A folder of a repository. Folders form a tree per repository (no
/// cycles); names are unique among the siblings. The path ("/Legal/2026")
/// is derived from the tree and refreshed when a folder is renamed or
/// moved. Only empty folders (no sub folders, no documents) can be deleted;
/// system folders are maintained by administrators only.
module uim.platform.dms_integration.domain.entities.folder;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// The deepest folder level.
enum int maxFolderDepth = 32;

struct Folder {
  mixin TenantEntity!FolderId;

  RepositoryId repositoryId;
  FolderId parentFolderId; /// "" = the root of the repository
  string name;
  string description;
  FolderType folderType = FolderType.standard;
  string path; /// "/Legal/2026" (derived)
  int depth; /// 0 for folders in the root (derived)
  bool inheritPermissions = true; /// permissions of the parent folders apply
  bool isReadOnly; /// documents in the folder cannot be changed

  bool isSystem() const {
    return folderType == FolderType.system;
  }

  void validate() const {
    requireName(name);
    if (name.canFind('/') || name.canFind('\\') || name == "." || name == "..")
      throw DmsException.invalid("error.invalidFolderName", name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireText(repositoryId.value, "repositoryId");
    if (parentFolderId == id && !id.isNull)
      throw DmsException.ruleViolation("rule.folderCycle", name);
    requireRange(depth, 0, maxFolderDepth, "depth");
  }
}

///
unittest {
  Folder f;
  f.id = FolderId("f1");
  f.name = "Legal";
  f.repositoryId = RepositoryId("r1");
  f.validate();
  f.name = "a/b";
  assert(failsWith(DmsErrorKind.invalid, () { f.validate(); }));
  f.name = "Legal";
  f.parentFolderId = f.id;
  assert(failsWith(DmsErrorKind.ruleViolation, () { f.validate(); }));
}
