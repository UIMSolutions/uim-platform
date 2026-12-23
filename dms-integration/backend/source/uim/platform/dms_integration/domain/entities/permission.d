/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An access control entry (CMIS ACE): a principal gets a permission level
/// on a repository, one of its folders or one of its documents. Entries on
/// a folder also apply to its sub folders and documents (unless a folder
/// stops the inheritance); entries on a repository apply to everything in it.
///
/// Restricted documents (confidential, strictly confidential) are visible
/// to their creator, managers and the principals of a matching entry only;
/// changing them needs at least the level "write".
///
/// Principals: user (the user name), role (a scope name of the caller:
/// Read, Write, Manage …), group (a role collection / scope of XSUAA) and
/// everyone. An entry may expire (validTo).
module uim.platform.dms_integration.domain.entities.permission;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

struct Permission {
  mixin TenantEntity!PermissionId;

  RepositoryId repositoryId;
  FolderId folderId; /// set: the entry is about the folder
  DocumentId documentId; /// set: the entry is about the document
  PrincipalType principalType = PrincipalType.user;
  string principalId; /// "" for everyone
  PermissionLevel level = PermissionLevel.read;
  string validTo; /// ISO date; "" = unlimited
  string description;

  /// "document", "folder" or "repository"
  string targetKind() const {
    return !documentId.isNull ? "document" : !folderId.isNull ? "folder" : "repository";
  }

  string targetId() const {
    return !documentId.isNull ? documentId.value : !folderId.isNull ? folderId.value : repositoryId.value;
  }

  bool isExpiredAt(long at) const {
    return validTo.length && plusDays(parseIsoTime(validTo, "validTo"), 1) <= at;
  }

  /// Does the entry apply to the caller (not expired)?
  bool appliesTo(const Caller caller, long at) const {
    if (isExpiredAt(at))
      return false;
    final switch (principalType) {
    case PrincipalType.everyone:
      return true;
    case PrincipalType.user:
      return principalId == caller.user.value;
    case PrincipalType.role:
    case PrincipalType.group:
      return caller.scopes.any!(s => s == principalId || s.endsWith("." ~ principalId));
    }
  }

  void validate() const {
    requireText(repositoryId.value, "repositoryId");
    if (!folderId.isNull && !documentId.isNull)
      throw DmsException.invalid("error.oneTarget");
    if (principalType == PrincipalType.everyone) {
      if (principalId.strip.length)
        throw DmsException.invalid("error.everyoneNoPrincipal");
    } else {
      requireText(principalId, "principalId");
      requireMaxLength(principalId, 200, "principalId");
    }
    parseIsoTime(validTo, "validTo");
    requireMaxLength(description, maxDescriptionLength, "description");
  }
}

///
unittest {
  Permission p;
  p.repositoryId = RepositoryId("r1");
  p.principalId = "ada";
  p.validate();
  assert(p.targetKind == "repository" && p.targetId == "r1");
  assert(p.appliesTo(Caller.withScopes("ada", [readScope]), 0) && !p.appliesTo(Caller.withScopes("bob", [readScope]), 0));
  p.principalType = PrincipalType.role;
  p.principalId = "Manage";
  assert(p.appliesTo(Caller.withScopes("bob", ["app!t1.Manage"]), 0));
  p.folderId = FolderId("f");
  p.documentId = DocumentId("d");
  assert(failsWith(DmsErrorKind.invalid, () { p.validate(); }));
  p.folderId = FolderId.init;
  p.principalType = PrincipalType.everyone;
  assert(failsWith(DmsErrorKind.invalid, () { p.validate(); }));
  p.principalId = "";
  p.validTo = "2026-01-31";
  assert(p.targetKind == "document" && p.isExpiredAt(parseIsoTime("2026-02-01")));
}
