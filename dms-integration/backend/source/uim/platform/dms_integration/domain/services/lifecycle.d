/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Pure lifecycle rules of documents and repositories: which status changes
/// are allowed, who may change a checked-out document, and the outcome of a
/// repository check (configuration completeness; the platform's
/// connectivity layer reports reachability).
module uim.platform.dms_integration.domain.services.lifecycle;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// The actions of the document lifecycle.
enum DocumentAction : string {
  activate = "activate", /// draft → active (release)
  obsolete = "obsolete", /// active → obsolete (superseded)
  archive = "archive", /// any → archived
  restore = "restore" /// archived → draft
}

/// The scope an action needs: release and supersede are editing, archive and restore management.
string scopeOf(DocumentAction action) pure {
  return action == DocumentAction.archive || action == DocumentAction.restore ? manageScope : editScope;
}

/// The status after the action; throws ruleViolation if the action is not allowed.
DocumentStatus nextDocumentStatus(DocumentStatus current, DocumentAction action, string name) {
  final switch (action) {
  case DocumentAction.activate:
    if (current != DocumentStatus.draft && current != DocumentStatus.obsolete)
      throw DmsException.ruleViolation("rule.activateStatus", name, cast(string) current);
    return DocumentStatus.active;
  case DocumentAction.obsolete:
    if (current != DocumentStatus.active)
      throw DmsException.ruleViolation("rule.notActive", name);
    return DocumentStatus.obsolete;
  case DocumentAction.archive:
    if (current == DocumentStatus.archived)
      throw DmsException.ruleViolation("rule.alreadyArchived", name);
    return DocumentStatus.archived;
  case DocumentAction.restore:
    if (current != DocumentStatus.archived)
      throw DmsException.ruleViolation("rule.notArchived", name);
    return DocumentStatus.draft;
  }
}

/// May the caller change the document now? Archived documents are read
/// only; a checked-out document belongs to the user who checked it out.
void requireEditable(const Document d, const Caller caller) {
  if (d.isArchived)
    throw DmsException.ruleViolation("rule.archivedReadOnly", d.name);
  if (d.isCheckedOut && d.checkedOutBy != caller.user && !caller.trusted)
    throw DmsException.ruleViolation("rule.checkedOutByOther", d.name, d.checkedOutBy.value);
}

/// The result of checking a repository: "" if the configuration is
/// complete, otherwise the stored message (encodeMessage) of the problem.
string checkRepository(const ContentRepository r) {
  if (r.status == RepositoryStatus.inactive)
    return encodeMessage("check.inactive", r.name);
  if (!isRemote(r.repositoryType))
    return "";
  if (r.externalUrl.strip.length == 0)
    return encodeMessage("check.noAddress", r.name);
  if (!r.externalUrl.toLower.startsWith("https://"))
    return encodeMessage("check.insecure", r.name);
  if (r.cmisVersion == CmisVersion.none)
    return encodeMessage("check.noCmisVersion", r.name);
  if (r.technicalUser.strip.length == 0)
    return encodeMessage("check.noCredential", r.name);
  return "";
}

///
unittest {
  assert(nextDocumentStatus(DocumentStatus.draft, DocumentAction.activate, "d") == DocumentStatus.active);
  assert(nextDocumentStatus(DocumentStatus.active, DocumentAction.obsolete, "d") == DocumentStatus.obsolete);
  assert(nextDocumentStatus(DocumentStatus.obsolete, DocumentAction.activate, "d") == DocumentStatus.active, "reactivate");
  assert(nextDocumentStatus(DocumentStatus.active, DocumentAction.archive, "d") == DocumentStatus.archived);
  assert(nextDocumentStatus(DocumentStatus.archived, DocumentAction.restore, "d") == DocumentStatus.draft);
  assert(failsWith(DmsErrorKind.ruleViolation, () { nextDocumentStatus(DocumentStatus.archived, DocumentAction.activate, "d"); }));
  assert(failsWith(DmsErrorKind.ruleViolation, () { nextDocumentStatus(DocumentStatus.draft, DocumentAction.obsolete, "d"); }));
  assert(scopeOf(DocumentAction.archive) == manageScope && scopeOf(DocumentAction.activate) == editScope);

  Document d;
  d.name = "Spec";
  d.checkedOutBy = UserId("ada");
  requireEditable(d, Caller.withScopes("ada", [editScope]));
  assert(failsWith(DmsErrorKind.ruleViolation, () { requireEditable(d, Caller.withScopes("bob", [editScope])); }));
  d.checkedOutBy = UserId.init;
  d.status = DocumentStatus.archived;
  assert(failsWith(DmsErrorKind.ruleViolation, () { requireEditable(d, Caller.system); }));

  ContentRepository r;
  r.name = "SharePoint";
  assert(checkRepository(r) == "", "managed repositories need nothing");
  r.repositoryType = RepositoryType.sharepoint;
  r.externalUrl = "http://sp";
  assert(checkRepository(r).startsWith("check.insecure"));
  r.externalUrl = "https://sp";
  r.cmisVersion = CmisVersion.v11;
  assert(checkRepository(r).startsWith("check.noCredential"));
  r.technicalUser = "SP_TECH";
  assert(checkRepository(r) == "");
}
