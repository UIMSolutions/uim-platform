/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A document to print. The content is kept as Base64 text (the size and a
/// SHA-256 checksum are computed from it) or referenced by a storage URI
/// (e.g. a document management system the print client can read). Documents
/// may expire; expired documents cannot be printed and are removed by the
/// housekeeping when no open task uses them.
module uim.platform.print.domain.entities.print_document;

import uim.platform.print;

mixin(ShowModule!());

@safe:

struct PrintDocument {
  mixin TenantEntity!PrintDocumentId;

  string fileName;
  string mimeType;
  DocumentFormat format = DocumentFormat.pdf;
  string description;
  string content; /// Base64 ("" if storageUri is used); never part of lists
  string storageUri;
  long sizeBytes; /// decoded size of the content
  string checksum; /// "sha256:<hex>" of the decoded content
  long expiresAt; /// std time; 0 = never

  bool hasContent() const {
    return content.length > 0;
  }

  bool isExpiredAt(long now) const {
    return expiresAt > 0 && expiresAt <= now;
  }

  void validate() const {
    requireId(id.value, "documentId");
    requireText(fileName, "fileName");
    requireMaxLength(fileName, 255, "fileName");
    if (fileName.any!(c => c == '/' || c == '\\' || c < ' '))
      throw PrtException.invalid("error.invalidFileName", fileName);
    if (!isValidMimeType(mimeType))
      throw PrtException.invalid("error.invalidMimeType", mimeType);
    requireMaxLength(description, 2000, "description");
    requireMaxLength(storageUri, 2000, "storageUri");
    if (content.length == 0 && storageUri.strip.length == 0)
      throw PrtException.invalid("error.documentSource");
  }
}

///
unittest {
  PrintDocument d;
  d.id = PrintDocumentId("d1");
  d.fileName = "invoice.pdf";
  d.mimeType = "application/pdf";
  assert(failsWith(PrtErrorKind.invalid, () { d.validate(); }), "content or storage URI");
  d.storageUri = "dms://invoices/4711";
  d.validate();
  d.fileName = "../etc/passwd";
  assert(failsWith(PrtErrorKind.invalid, () { d.validate(); }));
  d.fileName = "a.pdf";
  d.mimeType = "pdf";
  assert(failsWith(PrtErrorKind.invalid, () { d.validate(); }));
  d.expiresAt = 10;
  assert(d.isExpiredAt(10) && !d.isExpiredAt(9) && !d.hasContent);
}
