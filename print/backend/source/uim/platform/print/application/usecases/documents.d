/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Print documents (Print: own documents; Manage: all). The content (Base64)
/// is validated, measured and check-summed on upload and cannot change
/// afterwards; description and expiry can. A document used by open tasks
/// cannot be deleted.
module uim.platform.print.application.usecases.documents;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class ManageDocumentsUseCase : ResourceInteractor!(PrintDocument, PrintDocumentId, DocumentInput), IManageDocuments {
  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPrtRepository!(PrintDocument, PrintDocumentId) store() {
    return repos.documents;
  }

  protected override string term() {
    return "document";
  }

  protected override string eventPrefix() {
    return "document";
  }

  protected override string[] immutableAttributes() {
    return ["fileName", "mimeType", "format", "content", "storageUri"];
  }

  protected override DocumentInput toInput(const PrintDocument e) {
    return DocumentInput(e.fileName, e.mimeType, cast(string) e.format, e.description, e.content, e.storageUri,
      isoTimeText(e.expiresAt));
  }

  protected override void fromInput(TenantId t, ref PrintDocument e, DocumentInput i, bool creating, const Caller caller) {
    e.description = i.description.strip;
    auto expiry = i.expiresAt.strip;
    if (expiry.length)
      e.expiresAt = parseIsoTime(expiry, "expiresAt");
    else
      e.expiresAt = creating && policy.documentRetentionDays > 0 ? plusDays(now, policy.documentRetentionDays) : 0;
    if (!creating)
      return;
    e.fileName = i.fileName.strip;
    auto mime = i.mimeType.strip;
    e.format = i.format.strip.length ? parseDomainEnum!DocumentFormat(i.format, "format") : formatOf(mime, e.fileName);
    e.mimeType = mime.length ? mime : mimeTypeOf(e.format);
    e.content = compactBase64(i.content);
    auto facts = inspectContent(e.content, policy.maxDocumentBytes);
    e.sizeBytes = facts.sizeBytes;
    e.checksum = facts.checksum;
    e.storageUri = i.storageUri.strip;
  }

  protected override void authorizeWrite(TenantId t, const PrintDocument e, const Caller caller) {
    caller.requireOwnerOr(e.createdBy, printScope, manageScope);
  }

  protected override Json beforeRemove(TenantId t, const PrintDocument e, const Caller caller) {
    auto open = openTasks(t, "documentId", e.id.value);
    if (open > 0)
      throw PrtException.ruleViolation("rule.documentInUse", e.id.value, open.to!string);
    return Json(["sizeBytes": Json(e.sizeBytes)]);
  }

  DocumentContent content(TenantId t, PrintDocumentId id, const Caller caller) {
    return contentOf(get(t, id, caller));
  }
}

/// The content of a document (decoded bytes or the external storage URI).
DocumentContent contentOf(const PrintDocument d) {
  DocumentContent c;
  c.documentId = d.id.value;
  c.fileName = d.fileName;
  c.mimeType = d.mimeType;
  c.storageUri = d.storageUri;
  if (d.hasContent)
    c.bytes = decodeContent(d.content);
  return c;
}
