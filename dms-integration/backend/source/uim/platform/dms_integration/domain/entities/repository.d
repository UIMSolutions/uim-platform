/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A content repository: where documents are kept. "managed" repositories
/// are stored by the service; the other types connect a CMIS 1.0 / 1.1
/// repository (SharePoint, Google Workspace, OpenText, SAP S/4HANA DMS …)
/// through its browser binding address. Secrets are never stored here: the
/// technical user names a credential of the platform's credential store.
///
/// Folders and documents can only be changed while the repository is
/// active; maintenance and inactive repositories are read only. A
/// repository that still holds folders or documents cannot be deleted.
module uim.platform.dms_integration.domain.entities.repository;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// The largest capacity limit of a repository (1 PiB).
enum long maxCapacityBytes = 1L << 50;

struct ContentRepository {
  mixin TenantEntity!RepositoryId;

  string name;
  string description;
  RepositoryType repositoryType = RepositoryType.managed;
  RepositoryStatus status = RepositoryStatus.active;
  CmisVersion cmisVersion = CmisVersion.none;
  string externalUrl; /// CMIS browser binding address (connected types)
  string externalRepositoryId; /// the repository id in the connected system
  string technicalUser; /// name of the credential (connected types)
  bool versioningEnabled = true; /// check-in creates versions
  bool encryptionEnabled;
  bool fullTextSearchEnabled;
  bool isDefault; /// new documents without a repository go here
  long capacityLimitBytes; /// 0 = unlimited
  string[] allowedMimeTypes; /// empty: every type
  long lastCheckedAt; /// std time of the last connection check
  string lastError; /// stored message of the last failed check

  /// Can folders and documents be changed?
  bool writable() const {
    return status == RepositoryStatus.active;
  }

  /// Is the MIME type allowed ("" is always allowed; "image/*" matches every image)?
  bool allows(string mimeType) const {
    if (allowedMimeTypes.length == 0 || mimeType.length == 0)
      return true;
    foreach (m; allowedMimeTypes)
      if (sameName(m, mimeType) || (m.endsWith("/*") && mimeType.toLower.startsWith(m[0 .. $ - 1].toLower)))
        return true;
    return false;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireAddress(externalUrl, ["http", "https"], "externalUrl");
    requireMaxLength(externalRepositoryId, 200, "externalRepositoryId");
    requireMaxLength(technicalUser, 200, "technicalUser");
    requireRange(capacityLimitBytes, 0, maxCapacityBytes, "capacityLimitBytes");
    normalizeLabels(allowedMimeTypes, "allowedMimeTypes");
    if (isRemote(repositoryType)) {
      if (externalUrl.strip.length == 0)
        throw DmsException.invalid("error.required", "@field.externalUrl");
      if (cmisVersion == CmisVersion.none)
        throw DmsException.invalid("error.required", "@field.cmisVersion");
    } else if (externalUrl.strip.length)
      throw DmsException.ruleViolation("rule.managedNoAddress", name);
  }
}

///
unittest {
  ContentRepository r;
  r.name = "Contracts";
  r.validate();
  assert(r.writable && r.allows("application/pdf"));
  r.allowedMimeTypes = ["application/pdf", "image/*"];
  assert(r.allows("image/png") && r.allows("APPLICATION/PDF") && !r.allows("text/plain"));
  r.repositoryType = RepositoryType.sharepoint;
  assert(failsWith(DmsErrorKind.invalid, () { r.validate(); }), "connected types need an address");
  r.externalUrl = "https://sp.example.com/_vti_bin/cmis/rest";
  r.cmisVersion = CmisVersion.v11;
  r.validate();
  r.status = RepositoryStatus.maintenance;
  assert(!r.writable);
  r.repositoryType = RepositoryType.managed;
  assert(failsWith(DmsErrorKind.ruleViolation, () { r.validate(); }));
}
