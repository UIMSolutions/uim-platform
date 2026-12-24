/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A registered MTA archive (.mtar): what it contains (id, version and the
/// modules of its deployment descriptor), its file facts and the target
/// platforms. Archives are immutable in what identifies their content; an
/// archive in use by a solution or a running operation cannot be deleted.
module uim.platform.solution_lifecycle.domain.entities.mta_archive;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct MtaArchive {
  mixin TenantEntity!MtaArchiveId;

  string fileName;
  string mtaId;
  string mtaVersion;
  string description;
  string namespace_;
  long fileSizeBytes;
  string checksum; /// hexadecimal (SHA-256, SHA-1 or MD5), optional
  string[] targetPlatforms;
  string descriptor; /// the deployment descriptor (mtad) as JSON, optional
  bool validated; /// the descriptor was given and is consistent
  // taken from the descriptor
  MtaModule[] modules;
  string[] providedDependencies;
  string[] requiredDependencies;

  void validate() const {
    requireText(fileName, "fileName");
    requireMaxLength(fileName, 255, "fileName");
    if (fileName.any!(c => c < ' ' || c == '/' || c == '\\'))
      throw SolutionLifecycleException.invalid("error.fileName", fileName);
    requireMtaId(mtaId);
    requireVersion(mtaVersion);
    requireMaxLength(description, maxDescriptionLength, "description");
    if (namespace_.length)
      requireId(namespace_, "namespace");
    requireRange(fileSizeBytes, 0, 1L << 50, "fileSizeBytes");
    if (checksum.length && !isHexDigest(checksum))
      throw SolutionLifecycleException.invalid("error.checksum", checksum);
    foreach (p; targetPlatforms)
      requireMaxLength(p, 100, "targetPlatforms");
  }
}

/// 32, 40 or 64 hexadecimal digits.
bool isHexDigest(string text) pure {
  return [32, 40, 64].canFind(text.length) && text.all!(c => (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')
      || (c >= 'A' && c <= 'F'));
}

///
unittest {
  MtaArchive a;
  a.fileName = "shop.mtar";
  a.mtaId = "com.example.shop";
  a.mtaVersion = "1.0.0";
  a.validate();
  a.checksum = "xyz";
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { a.validate(); }));
  a.checksum = "d41d8cd98f00b204e9800998ecf8427e";
  a.validate();
  a.fileName = "../shop.mtar";
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { a.validate(); }), "no paths");
}
