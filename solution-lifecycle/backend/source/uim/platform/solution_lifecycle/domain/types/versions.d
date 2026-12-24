/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// MTA ids and versions ("1.4.0", "2.0.0-rc.1+build.7"; semantic versioning).
module uim.platform.solution_lifecycle.domain.types.versions;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

enum size_t maxMtaIdLength = 128;

/// Letters, digits, '.', '_' and '-'; 1-128 characters.
void requireMtaId(string id, string field = "mtaId") {
  requireText(id, field);
  foreach (char c; id) {
    auto ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '_' || c == '-';
    if (!ok || id.length > maxMtaIdLength)
      throw SolutionLifecycleException.invalid("error.invalidMtaId", "@field." ~ field, id);
  }
}

private bool isNumber(string s) pure {
  return s.length > 0 && s.length <= 18 && s.all!(c => c >= '0' && c <= '9');
}

/// One to three numbers, optionally "-<pre-release>" and "+<build>".
bool isValidVersion(string text) pure {
  if (text.length == 0 || text.length > 64)
    return false;
  auto plus = text.indexOf('+');
  auto core = plus >= 0 ? text[0 .. plus] : text;
  if (plus >= 0 && !isIdentifierList(text[plus + 1 .. $]))
    return false;
  auto dash = core.indexOf('-');
  if (dash >= 0 && !isIdentifierList(core[dash + 1 .. $]))
    return false;
  auto numbers = (dash >= 0 ? core[0 .. dash] : core).split(".");
  return numbers.length >= 1 && numbers.length <= 3 && numbers.all!(n => isNumber(n));
}

private bool isIdentifierList(string text) pure {
  return text.split(".").all!(p => p.length > 0 && p.all!(c => (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z')
      || (c >= 'A' && c <= 'Z') || c == '-')) && text.length > 0;
}

void requireVersion(string text, string field = "mtaVersion") {
  requireText(text, field);
  if (!isValidVersion(text))
    throw SolutionLifecycleException.invalid("error.invalidVersion", "@field." ~ field, text);
}

/// < 0, 0 or > 0 (semantic versioning precedence; missing numbers are 0,
/// the build part is ignored, a pre-release comes before its release).
int compareVersions(string a, string b) pure {
  static string release(string v) {
    auto plus = v.indexOf('+');
    return plus >= 0 ? v[0 .. plus] : v;
  }

  static int order(T)(T x, T y) {
    return x < y ? -1 : x > y ? 1 : 0;
  }

  static long part(string[] parts, size_t i) {
    return i < parts.length && isNumber(parts[i]) ? parts[i].to!long : 0;
  }

  auto ra = release(a), rb = release(b);
  auto da = ra.indexOf('-'), db = rb.indexOf('-');
  auto na = (da >= 0 ? ra[0 .. da] : ra).split("."), nb = (db >= 0 ? rb[0 .. db] : rb).split(".");
  foreach (i; 0 .. 3)
    if (auto c = order(part(na, i), part(nb, i)))
      return c;
  auto pa = da >= 0 ? ra[da + 1 .. $].split(".") : null, pb = db >= 0 ? rb[db + 1 .. $].split(".") : null;
  if (pa.length == 0 || pb.length == 0)
    return order(pa.length == 0 ? 1 : 0, pb.length == 0 ? 1 : 0);
  foreach (i; 0 .. min(pa.length, pb.length)) {
    auto x = isNumber(pa[i]), y = isNumber(pb[i]);
    auto c = x && y ? order(pa[i].to!long, pb[i].to!long) : x ? -1 : y ? 1 : order(pa[i], pb[i]);
    if (c)
      return c;
  }
  return order(pa.length, pb.length);
}

///
unittest {
  assert(isValidVersion("1.0.0") && isValidVersion("2.0.0-rc.1+b7") && isValidVersion("3"));
  assert(!isValidVersion("") && !isValidVersion("v1") && !isValidVersion("1..0") && !isValidVersion("1.2.3.4") && !isValidVersion("1.0-"));
  assert(compareVersions("1.10.0", "1.9.3") > 0 && compareVersions("1.0", "1.0.0") == 0 && compareVersions("1.0.0+a", "1.0.0+b") == 0);
  assert(compareVersions("2.0.0-rc.1", "2.0.0") < 0 && compareVersions("2.0.0-rc.2", "2.0.0-rc.10") < 0);
  assert(compareVersions("1.0.0-alpha", "1.0.0-alpha.1") < 0 && compareVersions("1.0.0-1", "1.0.0-alpha") < 0);
  requireMtaId("com.example.shop_ui-1");
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { requireMtaId("a b"); }));
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { requireVersion("latest"); }));
}
