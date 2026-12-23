/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Evaluation of the access control entries of restricted documents.
///
/// A restricted document (confidential, strictly confidential) is visible to
/// trusted callers, managers (scope Manage), its creator and the principals
/// of a matching, unexpired entry on the document, on one of its folders
/// (up to the first folder that stops the inheritance) or on its
/// repository (unless the inheritance was stopped). Changing it needs an
/// entry of at least the level "write". Other documents are open to every
/// user with the scopes of the operation.
module uim.platform.dms_integration.application.services.document_access;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// The folders whose entries apply to a document in folder (innermost
/// first) and whether the repository entries apply too.
Tuple!(string[], bool) applicableScopes(DmsRepositories repos, TenantId t, FolderId folder) {
  string[] folders;
  auto current = folder;
  foreach (level; 0 .. maxFolderDepth + 1) {
    if (current.isNull)
      return tuple(folders, true);
    auto f = repos.folders.findById(t, current);
    if (f.isNull || folders.canFind(current.value))
      return tuple(folders, true);
    folders ~= current.value;
    if (!f.inheritPermissions)
      return tuple(folders, false);
    current = f.parentFolderId;
  }
  return tuple(folders, true);
}

/// May the caller access the document with at least the level?
bool mayAccessDocument(DmsRepositories repos, TenantId t, const Document d, const Caller caller,
  PermissionLevel needed, long at) {
  if (caller.trusted || caller.has(manageScope) || !d.isRestricted || d.createdBy == caller.user)
    return true;
  auto scopes = applicableScopes(repos, t, d.folderId);
  foreach (p; repos.permissions.findByReference(t, "repositoryId", d.repositoryId.value)) {
    bool applicable;
    if (!p.documentId.isNull)
      applicable = p.documentId == d.id;
    else if (!p.folderId.isNull)
      applicable = scopes[0].canFind(p.folderId.value);
    else
      applicable = scopes[1];
    if (applicable && levelRank(p.level) >= levelRank(needed) && p.appliesTo(caller, at))
      return true;
  }
  return false;
}

///
unittest {
  auto repos = createRepositories(new MemoryDocumentStore);
  auto t = TenantId("t");
  Folder legal, nda;
  legal.id = FolderId("legal");
  legal.tenantId = t;
  legal.repositoryId = RepositoryId("r");
  repos.folders.save(legal);
  nda = legal;
  nda.id = FolderId("nda");
  nda.parentFolderId = legal.id;
  repos.folders.save(nda);
  Document d;
  d.id = DocumentId("d");
  d.tenantId = t;
  d.repositoryId = RepositoryId("r");
  d.folderId = nda.id;
  d.createdBy = UserId("ada");
  auto bob = Caller.withScopes("bob", [readScope, editScope]);
  assert(mayAccessDocument(repos, t, d, bob, PermissionLevel.write, 0), "internal documents are open");
  d.confidentiality = Confidentiality.confidential;
  assert(!mayAccessDocument(repos, t, d, bob, PermissionLevel.read, 0));
  assert(mayAccessDocument(repos, t, d, Caller.withScopes("ada", [readScope]), PermissionLevel.write, 0), "creator");
  Permission p;
  p.id = PermissionId("p");
  p.tenantId = t;
  p.repositoryId = RepositoryId("r");
  p.folderId = legal.id;
  p.principalId = "bob";
  repos.permissions.save(p);
  assert(mayAccessDocument(repos, t, d, bob, PermissionLevel.read, 0), "inherited from the parent folder");
  assert(!mayAccessDocument(repos, t, d, bob, PermissionLevel.write, 0), "read only");
  nda.inheritPermissions = false;
  repos.folders.save(nda);
  assert(!mayAccessDocument(repos, t, d, bob, PermissionLevel.read, 0), "inheritance stopped");
  assert(mayAccessDocument(repos, t, d, Caller.withScopes("eve", [manageScope]), PermissionLevel.all, 0));
}
