/// Value rules of customer and configuration data: e-mail addresses, phone
/// numbers, countries, locales, birth dates, URLs, versions of consent
/// statements and screen sets, segments and custom profile data.
module uim.platform.customer_identity.domain.types.names;

import uim.platform.customer_identity;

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
    throw CidException.invalid("error.required", "@field." ~ field);
  if (!isValidSemVer(version_))
    throw CidException.invalid("error.invalidVersion", "@field." ~ field, version_);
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

/// At most 20 labels (segments, locales) of 1-64 characters.
void requireLabels(const string[] labels, string field = "segments") {
  if (labels.length > 20)
    throw CidException.invalid("error.tooManyValues", "@field." ~ field, "20");
  foreach (l; labels)
    requireMaxLength(l, 64, field);
}

/// A plausible e-mail address (one @, a dot in the domain, no spaces).
bool isValidEmail(string email) pure {
  auto e = email.strip;
  auto at = e.indexOf('@');
  return at > 0 && at == e.lastIndexOf('@') && e[at + 1 .. $].canFind('.') && !e.canFind(' ') && e[$ - 1] != '.'
    && e.length <= 254;
}

/// "" or a valid e-mail address.
void requireEmail(string email, string field = "email") {
  if (email.strip.length && !isValidEmail(email))
    throw CidException.invalid("error.invalidEmail", email);
}

/// The canonical form of an e-mail address (trimmed, lowercase): the
/// login name of a customer.
string normalizeEmail(string email) pure {
  return email.strip.toLower;
}

/// "" or a phone number: an optional "+", then 6 to 20 digits; blanks,
/// "-", "/" and parentheses are allowed between them.
bool isValidPhone(string phone) pure {
  auto p = phone.strip;
  if (p.length == 0)
    return true;
  if (p.length > 32)
    return false;
  size_t digits;
  foreach (i, c; p) {
    if (isDigit(c))
      digits++;
    else if (!(c == '+' && i == 0) && c != ' ' && c != '-' && c != '/' && c != '(' && c != ')')
      return false;
  }
  return digits >= 6 && digits <= 20;
}

void requirePhone(string phone) {
  if (!isValidPhone(phone))
    throw CidException.invalid("error.invalidPhone", phone);
}

/// "" or an ISO 3166-1 alpha-2 country code ("DE", "US").
bool isValidCountry(string country) pure {
  return country.length == 0 || (country.length == 2 && country.all!(c => c >= 'A' && c <= 'Z'));
}

void requireCountry(string country) {
  if (!isValidCountry(country))
    throw CidException.invalid("error.invalidCountry", country);
}

/// A locale: a language ("de") with an optional region ("de-DE", "en_US").
bool isValidLocale(string locale) pure {
  auto l = locale.strip;
  if (l.length < 2 || l.length > 16)
    return false;
  auto sep = std.string.indexOfAny(l, "-_");
  auto language = sep >= 0 ? l[0 .. sep] : l;
  if (language.length < 2 || language.length > 3 || !language.all!(c => c >= 'a' && c <= 'z'))
    return false;
  return sep < 0 || (l.length > sep + 1 && l[sep + 1 .. $].all!(c => isAlnum(c) || c == '-' || c == '_'));
}

void requireLocale(string locale, string field = "locale") {
  if (!isValidLocale(locale))
    throw CidException.invalid("error.invalidValue", "@field." ~ field, locale, "en, de, de-DE, …");
}

/// "" or an ISO date in the past ("1990-05-17"); returns the std time.
long birthDateTime(string birthDate, long now) {
  auto d = birthDate.strip;
  if (d.length == 0)
    return 0;
  if (d.length != 10)
    throw CidException.invalid("error.invalidDate", "@field.birthDate", birthDate);
  auto t = parseIsoTime(d, "birthDate");
  if (now > 0 && t > now)
    throw CidException.invalid("error.birthDateFuture", birthDate);
  return t;
}

/// Full years between a birth date (std time) and now.
long ageAt(long birth, long now) @trusted {
  if (birth <= 0 || now <= birth)
    return 0;
  auto b = SysTime(birth, UTC()), n = SysTime(now, UTC());
  long years = n.year - b.year;
  if (n.month < b.month || (n.month == b.month && n.day < b.day))
    years--;
  return years;
}

/// "" or an http(s) URL without blanks (at most 2048 characters).
bool isValidUrl(string url) pure {
  if (url.length == 0)
    return true;
  return url.length <= 2048 && !url.canFind(' ') && (url.startsWith("https://") || url.startsWith("http://"))
    && url.length > 8;
}

void requireUrl(string url, string field) {
  if (!isValidUrl(url.strip))
    throw CidException.invalid("error.invalidUrl", "@field." ~ field, url);
}

/// "" or a JSON object as text (custom profile data); returns it compact.
string requireJsonObject(string text, string field) @trusted {
  auto t = text.strip;
  if (t.length == 0)
    return "";
  Json j;
  try
    j = parseJsonString(t);
  catch (Exception)
    throw CidException.invalid("error.jsonObject", "@field." ~ field);
  if (j.type != Json.Type.object)
    throw CidException.invalid("error.jsonObject", "@field." ~ field);
  return j.toString;
}

///
unittest {
  assert(isValidSemVer("1.0.0") && isValidSemVer("2.10.3-rc.1") && !isValidSemVer("1.0") && !isValidSemVer("01.0.0"));
  assert(failsWith(CidErrorKind.invalid, () { requireSemVer("latest"); }));
  assert(compareSemVer("1.2.0", "1.10.0") < 0 && compareSemVer("2.0.0-rc.1", "2.0.0") < 0 && compareSemVer("1.0.0", "1.0.0") == 0);
  assert(isValidEmail("ada@example.com") && !isValidEmail("ada@example") && !isValidEmail("a b@x.com"));
  assert(normalizeEmail(" Ada@Example.COM ") == "ada@example.com");
  assert(isValidPhone("+49 (30) 123-4567") && isValidPhone("") && !isValidPhone("12") && !isValidPhone("+49 abc 1234"));
  assert(isValidCountry("DE") && !isValidCountry("de") && !isValidCountry("DEU") && isValidCountry(""));
  assert(isValidLocale("de") && isValidLocale("de-DE") && isValidLocale("en_US") && !isValidLocale("D") && !isValidLocale("deutsch"));
  auto now = parseIsoTime("2026-06-01");
  assert(ageAt(birthDateTime("2010-06-02", now), now) == 15 && ageAt(birthDateTime("2010-06-01", now), now) == 16);
  assert(failsWith(CidErrorKind.invalid, () { birthDateTime("2027-01-01", now); }));
  assert(failsWith(CidErrorKind.invalid, () { birthDateTime("1.1.1990", now); }));
  assert(isValidUrl("https://accounts.google.com") && !isValidUrl("ftp://x") && isValidUrl(""));
  assert(requireJsonObject(` {"newsletter": "weekly"} `, "profileData") == `{"newsletter":"weekly"}`);
  assert(failsWith(CidErrorKind.invalid, () { requireJsonObject("[1]", "profileData"); }));
  assert(failsWith(CidErrorKind.invalid, () { requireLabels(new string[21]); }));
}
