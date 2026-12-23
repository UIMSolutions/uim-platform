/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A file of the file storage: findings, discharge letters, lab reports,
/// images, scanned consent forms or FHIR/CDA documents, optionally assigned
/// to a patient and filed in a virtual folder. The entity holds the
/// metadata; the bytes live in the file storage port.
module uim.platform.health_fhir.domain.entities.stored_file;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// The largest file of the file storage (the request size limit applies too).
enum size_t maxStoredFileBytes = 32 * 1024 * 1024;

struct StoredFile {
  TenantId tenantId;
  StoredFileId id;

  string name; /// file name as uploaded (no path)
  string folder; /// optional virtual folder ("reports/2026")
  string patientId; /// optional patient the document is about
  string description;
  string mimeType; /// from the file extension
  long sizeBytes;
  string sha256;
  string uploadedBy;
  long uploadedAt; /// std time

  bool isNull() const {
    return id.value.length == 0;
  }

  /// "folder/name" (or the name only).
  string path() const {
    return folder.length ? folder ~ "/" ~ name : name;
  }

  void validate() const {
    requireId(id.value, "fileId");
    requireText(name, "fileName");
    requireMaxLength(name, 255, "fileName");
    requireMaxLength(folder, 255, "folder");
    requireMaxLength(description, 1000, "description");
    if (patientId.length)
      requireId(patientId, "patientId");
    if (name.canFind('/') || name.canFind('\\') || name == "." || name == "..")
      throw HealthFhirException.invalid("error.invalidFileName", name);
    foreach (part; folder.split("/"))
      if (part == "." || part == ".." || part.canFind('\\'))
        throw HealthFhirException.invalid("error.invalidFolder", folder);
  }
}

/// A file name without directories ("C:\\tmp\\a.pdf" → "a.pdf").
string baseFileName(string name) pure {
  auto n = name.strip;
  auto slash = n.lastIndexOf('/');
  auto back = n.lastIndexOf('\\');
  auto cut = slash > back ? slash : back;
  return cut >= 0 ? n[cut + 1 .. $] : n;
}

/// A folder without leading / trailing / doubled slashes.
string normalizeFolder(string folder) pure {
  return folder.strip.split("/").map!(p => p.strip).filter!(p => p.length > 0).join("/");
}

/// The MIME type of a file name (clinical documents first).
string mimeTypeOf(string name) pure {
  import std.uni : toLower;
  import std.path : extension;

  switch (extension(name).toLower) {
  case ".pdf":
    return "application/pdf";
  case ".dcm", ".dicom":
    return "application/dicom";
  case ".json":
    return "application/fhir+json";
  case ".xml", ".cda":
    return "application/xml";
  case ".hl7":
    return "x-application/hl7-v2+er7";
  case ".png":
    return "image/png";
  case ".jpg", ".jpeg":
    return "image/jpeg";
  case ".tif", ".tiff":
    return "image/tiff";
  case ".csv":
    return "text/csv";
  case ".txt", ".md", ".log":
    return "text/plain";
  case ".docx":
    return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  case ".xlsx":
    return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
  case ".zip":
    return "application/zip";
  default:
    return "application/octet-stream";
  }
}

/// A tabler icon of a MIME type (web console).
string fileIconOf(string mimeType) pure {
  if (mimeType.startsWith("image/") || mimeType == "application/dicom")
    return "photo";
  if (mimeType == "application/pdf")
    return "file-type-pdf";
  if (mimeType.canFind("json") || mimeType.canFind("xml") || mimeType.canFind("hl7"))
    return "file-code";
  if (mimeType.startsWith("text/"))
    return "file-text";
  return "file";
}

///
unittest {
  StoredFile f;
  f.id = StoredFileId("f1");
  f.name = "discharge.pdf";
  f.validate();
  assert(f.path == "discharge.pdf");
  f.folder = "letters/2026";
  assert(f.path == "letters/2026/discharge.pdf");
  f.folder = "../etc";
  assert(failsWith(HealthFhirErrorKind.invalid, () { f.validate(); }));
  f.folder = "";
  f.patientId = "a b";
  assert(failsWith(HealthFhirErrorKind.invalid, () { f.validate(); }));
  assert(baseFileName("C:\\tmp\\a.pdf") == "a.pdf" && baseFileName("/x/y/b.txt") == "b.txt");
  assert(normalizeFolder(" /a//b/ ") == "a/b" && normalizeFolder("") == "");
  assert(mimeTypeOf("Scan.DCM") == "application/dicom" && mimeTypeOf("x.bin") == "application/octet-stream");
  assert(fileIconOf("image/png") == "photo" && fileIconOf("application/pdf") == "file-type-pdf");
}
