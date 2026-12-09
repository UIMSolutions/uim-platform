/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: semantic versions of projects and templates, git branches
/// and commits, repository URLs, labels and e-mail addresses.
module uim.platform.destination.domain.types.names;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

private bool isAlnum(dchar c) pure {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

private bool isDigit(dchar c) pure {
  return c >= '0' && c <= '9';
}

/// A semantic version "MAJOR.MINOR.PATCH" with an optional pre-release
/// ("1.0.0-rc.1"); no leading zeros in the numbers.
bool isValidSemVer(string version_) pure {
  auto v = version_;
  if (v.length == 0 || v.length > 64)
    return false;
  auto dash = v.indexOf('-');
  auto core = dash >= 0 ? v[0 .. dash] : v;
  auto pre = dash >= 0 ? v[dash + 1 .. $] : "";
  auto parts = core.split(".");
  if (parts.length != 3)
    return false;
  foreach (p; parts)
    if (p.length == 0 || !p.all!isDigit || (p.length > 1 && p[0] == '0'))
      return false;
  if (dash >= 0 && (pre.length == 0 || !pre.all!(c => isAlnum(c) || c == '.' || c == '-')))
    return false;
  return true;
}

void requireSemVer(string version_, string field = "version") {
  if (version_.strip.length == 0)
    throw DstException.invalid("error.required", "@field." ~ field);
  if (!isValidSemVer(version_))
    throw DstException.invalid("error.invalidVersion", "@field." ~ field, version_);
}

/// The numbers of a semantic version ([major, minor, patch]).
long[3] semVerParts(string version_) {
  long[3] r;
  auto core = version_.indexOf('-') >= 0 ? version_[0 .. version_.indexOf('-')] : version_;
  foreach (i, p; core.split(".")) {
    if (i >= 3)
      break;
    try
      r[i] = p.to!long;
    catch (Exception) {
    }
  }
  return r;
}

/// -1, 0 or 1 (pre-releases order before their release).
int compareSemVer(string a, string b) {
  auto x = semVerParts(a), y = semVerParts(b);
  foreach (i; 0 .. 3)
    if (x[i] != y[i])
      return x[i] < y[i] ? -1 : 1;
  auto preA = a.indexOf('-') >= 0, preB = b.indexOf('-') >= 0;
  if (preA != preB)
    return preA ? -1 : 1;
  return a < b ? -1 : (a > b ? 1 : 0);
}

/// Git branch name: 1-100 characters of letters, digits and . _ - /, not
/// starting or ending with "/" and without "..".
bool isValidBranch(string branch) pure {
  if (branch.length == 0 || branch.length > 100 || branch[0] == '/' || branch[$ - 1] == '/' || branch.canFind(".."))
    return false;
  return branch.all!(c => isAlnum(c) || c == '.' || c == '_' || c == '-' || c == '/');
}

void requireBranch(string branch) {
  if (!isValidBranch(branch))
    throw DstException.invalid("error.invalidBranch", branch);
}

/// "" or a git commit id (7-40 hex characters).
bool isValidCommit(string commit) pure {
  return commit.length == 0 || (commit.length >= 7 && commit.length <= 40
    && commit.all!(c => isDigit(c) || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')));
}

void requireCommit(string commit) {
  if (!isValidCommit(commit))
    throw DstException.invalid("error.invalidCommit", commit);
}

/// "" or an http(s) or git URL without blanks.
bool isValidRepositoryUrl(string url) pure {
  if (url.length == 0)
    return true;
  return url.length <= 512 && !url.canFind(' ') && (url.startsWith("https://") || url.startsWith("http://")
    || url.startsWith("git@") || url.startsWith("ssh://"));
}

void requireRepositoryUrl(string url) {
  if (!isValidRepositoryUrl(url))
    throw DstException.invalid("error.invalidUrl", url);
}

/// At most 20 labels of 1-64 characters.
void requireLabels(const string[] labels) {
  if (labels.length > 20)
    throw DstException.invalid("error.tooManyLabels", "20");
  foreach (l; labels)
    requireMaxLength(l, 64, "labels");
}

/// "" or a plausible e-mail address (one @, a dot in the domain, no spaces).
bool isValidEmail(string email) pure {
  auto e = email.strip;
  auto at = e.indexOf('@');
  return at > 0 && at == e.lastIndexOf('@') && e[at + 1 .. $].canFind('.') && !e.canFind(' ') && e[$ - 1] != '.'
    && e.length <= 254;
}

void requireEmail(string email, string field = "email") {
  if (email.strip.length && !isValidEmail(email))
    throw DstException.invalid("error.invalidEmail", email);
}

/// A host name segment: lowercase letters, digits and "-" ("Book Shop" → "book-shop").
string slugOf(string name) pure {
  string s;
  bool dash;
  foreach (dchar c; name) {
    auto lower = c >= 'A' && c <= 'Z' ? cast(dchar)(c + 32) : c;
    if ((lower >= 'a' && lower <= 'z') || isDigit(lower)) {
      if (dash && s.length)
        s ~= '-';
      s ~= cast(char) lower;
      dash = false;
    } else
      dash = true;
  }
  return s.length > 40 ? s[0 .. 40] : s;
}

///
unittest {
  assert(isValidSemVer("1.0.0") && isValidSemVer("2.10.3-rc.1") && !isValidSemVer("1.0") && !isValidSemVer("01.0.0"));
  assert(!isValidSemVer("1.0.0-") && !isValidSemVer("v1.0.0"));
  assert(failsWith(DstErrorKind.invalid, () { requireSemVer("latest"); }));
  assert(compareSemVer("1.2.0", "1.10.0") < 0 && compareSemVer("2.0.0-rc.1", "2.0.0") < 0 && compareSemVer("1.0.0", "1.0.0") == 0);
  assert(isValidBranch("main") && isValidBranch("feature/login-2") && !isValidBranch("a..b") && !isValidBranch("/x"));
  assert(isValidCommit("") && isValidCommit("a1b2c3d") && !isValidCommit("xyz1234") && !isValidCommit("abc"));
  assert(isValidRepositoryUrl("https://github.com/acme/bookshop") && !isValidRepositoryUrl("ftp://x") && isValidRepositoryUrl(""));
  assert(isValidEmail("ops@example.com") && !isValidEmail("ops@example") && !isValidEmail("a b@x.com"));
  assert(failsWith(DstErrorKind.invalid, () { requireLabels(new string[21]); }));
  assert(slugOf("Book Shop (CAP)") == "book-shop-cap" && slugOf("--a--") == "a");
}
