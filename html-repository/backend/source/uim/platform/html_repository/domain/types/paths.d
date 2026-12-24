/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules of the repository: application names, cloud service names,
/// version codes, file paths inside a version and route paths.
module uim.platform.html_repository.domain.types.paths;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

enum size_t maxAppNameLength = 64;
enum size_t maxFilePathLength = 1024;
enum size_t maxRoutePathLength = 256;

private bool isAlnum(dchar c) pure {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

/// Application names appear in URLs (/content/<name>/…): a letter or digit,
/// then letters, digits, '.', '_' and '-'.
bool isValidAppName(string name) pure {
  return isValidId(name) && name.length <= maxAppNameLength;
}

void requireAppName(string name) {
  requireText(name, "name");
  if (!isValidAppName(name))
    throw HtmlRepositoryException.invalid("error.appName", name);
}

/// "" or the sap.cloud.service name ("uim.orders"): dot separated segments of
/// letters, digits, '_' and '-'.
void requireCloudService(string service) {
  if (service.length == 0)
    return;
  auto ok = service.length <= 100 && service.split(".").all!(s => s.length > 0 && isAlnum(s[0])
      && s.all!(c => isAlnum(c) || c == '_' || c == '-'));
  if (!ok)
    throw HtmlRepositoryException.invalid("error.cloudService", service);
}

/// Semantic version "1.2.3" with an optional pre-release / build suffix
/// ("1.2.3-rc.1", "2.0.0+42").
bool isValidVersionCode(string code) pure {
  if (code.length == 0 || code.length > 64)
    return false;
  auto cut = code.length;
  foreach (i, c; code)
    if (c == '-' || c == '+') {
      cut = i;
      break;
    }
  auto core = code[0 .. cut].split(".");
  if (core.length != 3)
    return false;
  foreach (p; core)
    if (p.length == 0 || p.length > 9 || !p.all!(c => c >= '0' && c <= '9') || (p.length > 1 && p[0] == '0'))
      return false;
  auto suffix = code[cut .. $];
  return suffix.length != 1 && suffix.all!(c => isAlnum(c) || c == '.' || c == '-' || c == '+');
}

void requireVersionCode(string code) {
  requireText(code, "versionCode");
  if (!isValidVersionCode(code))
    throw HtmlRepositoryException.invalid("error.versionCode", code);
}

/// Order of two version codes (semantic versioning, pre-releases before the
/// release): negative, 0 or positive. Invalid codes compare as text.
int compareVersionCodes(string a, string b) {
  if (!isValidVersionCode(a) || !isValidVersionCode(b))
    return cmp(a, b);
  static string[] parts(string code, out string pre) {
    auto plus = code.indexOf('+');
    if (plus >= 0)
      code = code[0 .. plus];
    auto dash = code.indexOf('-');
    pre = dash >= 0 ? code[dash + 1 .. $] : "";
    return (dash >= 0 ? code[0 .. dash] : code).split(".");
  }

  string preA, preB;
  auto pa = parts(a, preA), pb = parts(b, preB);
  foreach (i; 0 .. 3) {
    auto x = pa[i].to!long, y = pb[i].to!long;
    if (x != y)
      return x < y ? -1 : 1;
  }
  if (preA == preB)
    return 0;
  if (preA.length == 0)
    return 1;
  if (preB.length == 0)
    return -1;
  return cmp(preA, preB);
}

/// "/webapp//index.html " → "webapp/index.html" (backslashes, empty and blank
/// segments dropped).
string normalizeFilePath(string path) pure {
  return path.strip.replace("\\", "/").split("/").map!(s => s.strip).filter!(s => s.length > 0).join("/");
}

/// A relative path of valid file names; no ".." or "." segments.
bool isValidFilePath(string path) pure {
  if (path.length == 0 || path.length > maxFilePathLength)
    return false;
  foreach (segment; path.split("/"))
    if (!isValidFileName(segment))
      return false;
  return true;
}

void requireFilePath(string path, string field = "path") {
  requireText(path, field);
  if (!isValidFilePath(path))
    throw HtmlRepositoryException.invalid("error.filePath", path);
}

/// A route path: "/" or "/" followed by segments of letters, digits and
/// "._~-"; no trailing slash, no "..".
bool isValidRoutePath(string path) pure {
  if (path == "/")
    return true;
  if (path.length < 2 || path.length > maxRoutePathLength || path[0] != '/' || path[$ - 1] == '/')
    return false;
  foreach (segment; path[1 .. $].split("/"))
    if (segment.length == 0 || segment == "." || segment == ".." || !segment.all!(c => isAlnum(c) || c == '.'
        || c == '_' || c == '~' || c == '-'))
      return false;
  return true;
}

void requireRoutePath(string path, string field) {
  requireText(path, field);
  if (!isValidRoutePath(path))
    throw HtmlRepositoryException.invalid("error.routePath", "@field." ~ field, path);
}

/// "orders/" → "/orders", "" → "/" (the form routes are stored in).
string normalizeRoutePath(string path) pure {
  auto p = "/" ~ path.strip.replace("\\", "/").split("/").filter!(s => s.length > 0).join("/");
  return p;
}

/// "" or a Cache-Control value of printable ASCII without quotes or control characters.
void requireCacheControl(string value) {
  requireMaxLength(value, 200, "cacheControl");
  if (value.any!(c => c < 0x20 || c > 0x7e || c == '"'))
    throw HtmlRepositoryException.invalid("error.cacheControl", value);
}

///
unittest {
  assert(isValidAppName("orders-ui") && !isValidAppName("orders ui") && !isValidAppName("-x"));
  requireCloudService("uim.orders");
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { requireCloudService("uim..orders"); }));
  assert(isValidVersionCode("1.0.0") && isValidVersionCode("1.2.3-rc.1") && isValidVersionCode("2.0.0+42"));
  assert(!isValidVersionCode("1.0") && !isValidVersionCode("01.0.0") && !isValidVersionCode("1.0.0-") && !isValidVersionCode("v1.0.0"));
  assert(compareVersionCodes("1.10.0", "1.9.9") > 0 && compareVersionCodes("1.0.0-rc.1", "1.0.0") < 0);
  assert(compareVersionCodes("1.0.0+1", "1.0.0+2") == 0);
  assert(normalizeFilePath(" /webapp//index.html ") == "webapp/index.html" && normalizeFilePath("a\\b.js") == "a/b.js");
  assert(isValidFilePath("webapp/i18n/i18n_de.properties") && !isValidFilePath("a/../b") && !isValidFilePath(""));
  assert(isValidRoutePath("/") && isValidRoutePath("/orders/v1") && !isValidRoutePath("orders") && !isValidRoutePath("/a/")
      && !isValidRoutePath("/a/../b"));
  assert(normalizeRoutePath("orders/") == "/orders" && normalizeRoutePath("") == "/");
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { requireCacheControl("max-age=\"1\""); }));
  requireCacheControl("public, max-age=3600");
}
