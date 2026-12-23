/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A frozen version of a document, created by a check-in (and by the
/// creation of a document). Versions are never changed; they go with their
/// document. The content stays in the file storage, so every version can
/// be downloaded.
module uim.platform.dms_integration.domain.entities.document_version;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

struct DocumentVersion {
  mixin TenantEntity!DocumentVersionId;

  DocumentId documentId;
  RepositoryId repositoryId;
  string versionLabel; /// "1.0"
  bool isMajorVersion = true;
  string comment; /// check-in comment
  string name; /// name of the document at the check-in
  string fileName;
  string mimeType;
  long sizeBytes;
  string checksum;
  StoredFileId contentFileId;

  void validate() const {
    requireText(documentId.value, "documentId");
    requireText(versionLabel, "versionLabel");
    requireMaxLength(comment, 1000, "comment");
  }
}

/// The version of a document as it is now.
DocumentVersion snapshotOf(const Document d, bool major, string comment) {
  DocumentVersion v;
  v.documentId = d.id;
  v.repositoryId = d.repositoryId;
  v.versionLabel = d.versionLabel;
  v.isMajorVersion = major;
  v.comment = comment.strip;
  v.name = d.name;
  v.fileName = d.fileName;
  v.mimeType = d.mimeType;
  v.sizeBytes = d.sizeBytes;
  v.checksum = d.checksum;
  v.contentFileId = d.contentFileId;
  return v;
}

///
unittest {
  Document d;
  d.id = DocumentId("d1");
  d.name = "Spec";
  d.majorVersion = 2;
  d.minorVersion = 1;
  auto v = snapshotOf(d, false, " typo ");
  assert(v.versionLabel == "2.1" && v.comment == "typo" && !v.isMajorVersion && v.documentId == d.id);
  v.validate();
}

/// Sort key of a version label: "2.10" ranks above "2.9" and "10.0" above "9.4".
long versionRank(string label) @safe pure {
  import std.algorithm : findSplit;
  import std.conv : to, ConvException;

  try {
    auto parts = label.findSplit(".");
    return parts[0].to!long * 1_000_000 + (parts[2].length ? parts[2].to!long : 0);
  } catch (ConvException) {
    return 0;
  }
}

///
unittest {
  assert(versionRank("2.10") > versionRank("2.9") && versionRank("10.0") > versionRank("9.4"));
  assert(versionRank("1.0") == 1_000_000 && versionRank("x") == 0);
}
