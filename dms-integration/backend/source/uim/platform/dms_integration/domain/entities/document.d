/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A document: its metadata, the current content (a file of the file
/// storage) and its version. Documents live in a repository, optionally in
/// one of its folders.
///
/// Versioning (CMIS style): a check-out reserves the document for one user;
/// only that user changes it until the check-in, which freezes the state as
/// a new version (major: 2.0, minor: 1.1). Without a check-out new content
/// of a versioned repository is checked in as a minor version right away.
///
/// Lifecycle: draft → active → obsolete; any → archived → draft (restore).
/// Archived documents are read only.
module uim.platform.dms_integration.domain.entities.document;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

enum size_t maxTags = 50;

struct Document {
  mixin TenantEntity!DocumentId;

  RepositoryId repositoryId;
  FolderId folderId; /// "" = the root of the repository
  string name;
  string description;
  DocumentType documentType = DocumentType.generic;
  DocumentStatus status = DocumentStatus.draft;
  Confidentiality confidentiality = Confidentiality.internal;
  string language; /// "en", "de", …
  string[] tags;
  string externalId; /// id in a connected system
  string validFrom; /// ISO date
  string validTo; /// ISO date: the document expires afterwards
  // content (set by uploads)
  string fileName;
  string mimeType;
  long sizeBytes;
  string checksum; /// SHA-256 of the content
  StoredFileId contentFileId;
  // versioning
  int majorVersion = 1;
  int minorVersion;
  long versionCount; /// number of frozen versions
  UserId checkedOutBy;
  long checkedOutAt; /// std time

  /// "1.0", "2.3"
  string versionLabel() const {
    return majorVersion.to!string ~ "." ~ minorVersion.to!string;
  }

  bool isCheckedOut() const {
    return !checkedOutBy.isNull;
  }

  bool hasContent() const {
    return !contentFileId.isNull;
  }

  bool isArchived() const {
    return status == DocumentStatus.archived;
  }

  /// Restricted documents are visible to their creator, managers and the
  /// principals of a permission only.
  bool isRestricted() const {
    return confidentiality == Confidentiality.confidential || confidentiality == Confidentiality.strictlyConfidential;
  }

  /// Has validTo passed (std time "at")?
  bool isExpiredAt(long at) const {
    return validTo.length && plusDays(parseIsoTime(validTo, "validTo"), 1) <= at;
  }

  /// The version after a check-in.
  void advanceVersion(bool major) {
    if (major) {
      majorVersion++;
      minorVersion = 0;
    } else
      minorVersion++;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, 4000, "description");
    requireText(repositoryId.value, "repositoryId");
    requireMaxLength(language, 10, "language");
    requireMaxLength(externalId, 200, "externalId");
    requireMaxLength(fileName, 255, "fileName");
    if (normalizeLabels(tags, "tags", maxTags).length != tags.length)
      throw DmsException.invalid("error.duplicateLabels", "@field.tags");
    auto from = parseIsoTime(validFrom, "validFrom");
    auto to = parseIsoTime(validTo, "validTo");
    if (from && to && to < from)
      throw DmsException.invalid("error.validityRange", validFrom, validTo);
  }
}

///
unittest {
  Document d;
  d.id = DocumentId("d1");
  d.name = "Master Service Agreement";
  d.repositoryId = RepositoryId("r1");
  d.validate();
  assert(d.versionLabel == "1.0" && !d.isCheckedOut && !d.hasContent && !d.isRestricted);
  d.advanceVersion(false);
  d.advanceVersion(false);
  assert(d.versionLabel == "1.2");
  d.advanceVersion(true);
  assert(d.versionLabel == "2.0");
  d.validFrom = "2026-02-01";
  d.validTo = "2026-01-01";
  assert(failsWith(DmsErrorKind.invalid, () { d.validate(); }));
  d.validTo = "2026-03-31";
  d.validate();
  assert(d.isExpiredAt(parseIsoTime("2026-04-01")) && !d.isExpiredAt(parseIsoTime("2026-03-31T12:00:00Z")));
  d.tags = ["legal", "legal"];
  assert(failsWith(DmsErrorKind.invalid, () { d.validate(); }));
}
