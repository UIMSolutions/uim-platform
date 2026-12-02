/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules of the Databricks objects: Unity Catalog identifiers,
/// workspace paths, storage locations, cron schedules, semantic versions,
/// URLs, e-mail addresses and JSON parameter objects.
module uim.platform.databricks.domain.types.names;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

/// Unity Catalog identifier: a letter or "_", then letters, digits or "_"
/// (1-255 characters; catalog, schema and table names).
bool isValidIdentifier(string name) pure {
  if (name.length == 0 || name.length > 255)
    return false;
  foreach (i, c; name) {
    auto letter = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
    if (i == 0 && !letter)
      return false;
    if (!letter && !(c >= '0' && c <= '9'))
      return false;
  }
  return true;
}

void requireIdentifier(string name, string field) {
  if (!isValidIdentifier(name))
    throw DbxException.invalid("error.invalidIdentifier", "@field." ~ field, name);
}

/// Workspace path of a notebook or an experiment: absolute ("/…"), no empty
/// segments, no "." / ".." segments, no control characters, at most 1024 characters.
bool isValidWorkspacePath(string path) pure {
  if (path.length < 2 || path.length > 1024 || path[0] != '/' || path[$ - 1] == '/')
    return false;
  foreach (segment; path[1 .. $].split("/"))
    if (segment.length == 0 || segment == "." || segment == "..")
      return false;
  foreach (c; path)
    if (c < 0x20 || c == 0x7f)
      return false;
  return true;
}

void requireWorkspacePath(string path, string field) {
  if (!isValidWorkspacePath(path))
    throw DbxException.invalid("error.invalidPath", "@field." ~ field, path);
}

/// The last segment of a workspace path ("/Repos/etl/ingest" → "ingest").
string pathLeaf(string path) pure {
  auto slash = path.lastIndexOf('/');
  return slash >= 0 ? path[slash + 1 .. $] : path;
}

/// Cloud storage locations of external tables, experiment artifacts and
/// workspace roots.
enum string[] storageSchemes = ["s3://", "abfss://", "gs://", "dbfs:/", "file:/"];

/// "" or a location with a known scheme (no blanks).
void requireOptionalStorageLocation(string location, string field) {
  auto l = location.strip;
  if (l.length == 0)
    return;
  if (l.length > 1024 || l.canFind(' ') || !storageSchemes.any!(s => l.startsWith(s)))
    throw DbxException.invalid("error.invalidLocation", "@field." ~ field, location, storageSchemes.join(", "));
}

/// "" or an https URL.
void requireOptionalUrl(string url, string field) {
  auto u = url.strip;
  if (u.length == 0)
    return;
  if (u.length > 500 || !u.startsWith("https://") || u.length < 9 || u.canFind(' '))
    throw DbxException.invalid("error.invalidUrl", "@field." ~ field, url);
}

/// Quartz-like cron of Databricks jobs, reduced to 5 or 6 blank separated
/// fields of [0-9*/,?LW#-] and three-letter names (MON, JAN).
bool isValidCron(string cron) pure {
  auto fields = cron.split!(c => c == ' ' || c == '\t').filter!(f => f.length > 0).array;
  if (fields.length < 5 || fields.length > 7)
    return false;
  foreach (f; fields)
    foreach (c; f) {
      auto ok = (c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || "*/,?#-".canFind(c);
      if (!ok)
        return false;
    }
  return true;
}

/// "" or a valid cron schedule.
void requireOptionalCron(string cron, string field) {
  if (cron.strip.length && !isValidCron(cron.strip))
    throw DbxException.invalid("error.invalidCron", "@field." ~ field, cron);
}

/// Semantic version "1.2.3" (pre-release suffix allowed: "2.0.0-rc1").
bool isValidSemver(string v) pure {
  auto core = v;
  auto dash = v.indexOf('-');
  if (dash >= 0)
    core = v[0 .. dash];
  auto parts = core.split(".");
  if (parts.length != 3 || v.length > 64)
    return false;
  foreach (p; parts)
    if (p.length == 0 || !p.all!(c => c >= '0' && c <= '9'))
      return false;
  return true;
}

void requireSemver(string v, string field) {
  if (!isValidSemver(v))
    throw DbxException.invalid("error.invalidVersion", "@field." ~ field, v);
}

/// "" or a JSON object (job and run parameters).
void requireOptionalJsonObject(string text, string field) @trusted {
  if (text.strip.length == 0)
    return;
  Json j;
  try
    j = parseJsonString(text);
  catch (Exception)
    throw DbxException.invalid("error.invalidJson", "@field." ~ field);
  if (j.type != Json.Type.object)
    throw DbxException.invalid("error.invalidJson", "@field." ~ field);
  if (text.length > 16_384)
    throw DbxException.invalid("error.tooLong", "@field." ~ field, "16384");
}

/// "" or a plausible e-mail address (one @, a dot in the domain, no spaces).
void requireEmail(string email, string field = "email") {
  auto e = email.strip;
  if (e.length == 0)
    return;
  auto at = e.indexOf('@');
  if (at <= 0 || at != e.lastIndexOf('@') || !e[at + 1 .. $].canFind('.') || e.canFind(' ') || e[$ - 1] == '.'
    || e.length > 254)
    throw DbxException.invalid("error.invalidEmail", email);
}

/// "key=value" tags: 1-64 characters each, at most 50.
void requireTags(const string[] tags, string field = "tags") {
  if (tags.length > 50)
    throw DbxException.invalid("error.range", "@field." ~ field, "0", "50");
  foreach (t; tags)
    if (t.strip.length == 0 || t.length > 64 || t.canFind('\n'))
      throw DbxException.invalid("error.invalidTag", t);
}

///
unittest {
  assert(isValidIdentifier("sales_2026") && isValidIdentifier("_tmp") && !isValidIdentifier("2x") && !isValidIdentifier("a-b"));
  assert(isValidWorkspacePath("/Repos/etl/ingest") && !isValidWorkspacePath("relative") && !isValidWorkspacePath("/a//b"));
  assert(!isValidWorkspacePath("/a/../b") && !isValidWorkspacePath("/a/"));
  assert(pathLeaf("/Repos/etl/ingest") == "ingest");
  requireOptionalStorageLocation("s3://bucket/path", "storageLocation");
  assert(failsWith(DbxErrorKind.invalid, () { requireOptionalStorageLocation("ftp://x", "storageLocation"); }));
  assert(isValidCron("0 0 2 * * ?") && isValidCron("*/15 * * * *") && !isValidCron("daily") && !isValidCron("0 0 ; * *"));
  assert(isValidSemver("1.2.3") && isValidSemver("2.0.0-rc1") && !isValidSemver("1.2") && !isValidSemver("v1.2.3"));
  requireOptionalJsonObject(`{"date": "2026-01-01"}`, "parameters");
  assert(failsWith(DbxErrorKind.invalid, () { requireOptionalJsonObject("[1]", "parameters"); }));
  assert(failsWith(DbxErrorKind.invalid, () { requireOptionalUrl("http://x", "url"); }));
  assert(failsWith(DbxErrorKind.invalid, () { requireEmail("ada@example"); }));
  requireTags(["team=bi"]);
}
