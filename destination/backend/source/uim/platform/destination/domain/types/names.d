/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: names of destinations and fragments, URLs, additional
/// properties ("key=value"), e-mail addresses.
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

enum size_t maxNameLength = 200;

/// Name of a destination or fragment (as in SAP BTP): 1-200 characters of
/// letters, digits, "_" and "-", starting with a letter or digit.
bool isValidName(string name) pure {
  if (name.length == 0 || name.length > maxNameLength || !isAlnum(name[0]))
    return false;
  return name.all!(c => isAlnum(c) || c == '_' || c == '-');
}

void requireName(string name, string field = "name") {
  if (name.strip.length == 0)
    throw DstException.invalid("error.required", "@field." ~ field);
  if (!isValidName(name))
    throw DstException.invalid("error.invalidName", name);
}

/// The scheme of a URL in lower case ("HTTPS://x" → "https"; "" without "://").
string urlScheme(string url) pure {
  auto i = url.indexOf("://");
  return i > 0 ? url[0 .. i].toLower : "";
}

/// The host of a URL ("https://user@erp.example.com:8443/x" → "erp.example.com").
string urlHost(string url) pure {
  auto i = url.indexOf("://");
  auto rest = i > 0 ? url[i + 3 .. $] : url;
  foreach (sep; ['/', '?', '#'])
    if (rest.indexOf(sep) >= 0)
      rest = rest[0 .. rest.indexOf(sep)];
  if (rest.lastIndexOf('@') >= 0)
    rest = rest[rest.lastIndexOf('@') + 1 .. $];
  if (rest.startsWith("[")) // IPv6
    return rest.indexOf(']') > 0 ? rest[1 .. rest.indexOf(']')] : "";
  return rest.indexOf(':') >= 0 ? rest[0 .. rest.indexOf(':')] : rest;
}

/// An absolute URL with one of the schemes, a host and no blanks.
bool isValidUrl(string url, const string[] schemes) pure {
  if (url.length == 0 || url.length > 2048 || url.canFind(' ') || url.canFind('\n'))
    return false;
  return schemes.canFind(urlScheme(url)) && urlHost(url).length > 0;
}

/// "host:port" (TCP destinations; also "[::1]:22").
bool isValidAddress(string address) pure {
  auto colon = address.lastIndexOf(':');
  if (colon <= 0 || colon == address.length - 1)
    return false;
  auto port = address[colon + 1 .. $];
  if (!port.all!isDigit || port.length > 5 || port.to!long > 65_535)
    return false;
  auto host = address[0 .. colon];
  return !host.canFind(' ') && !host.canFind('/');
}

void requireUrl(string url, string field, const string[] schemes) {
  if (url.strip.length == 0)
    throw DstException.invalid("error.required", "@field." ~ field);
  if (!isValidUrl(url, schemes))
    throw DstException.invalid("error.invalidUrl", "@field." ~ field, url, schemes.map!(s => s ~ "://").join(", "));
}

/// Key of an additional property ("sap-client", "jco.client.ashost",
/// "URL.headers.X-Api-Key"): 1-200 of [A-Za-z0-9._-], starting with a letter.
bool isValidPropertyKey(string key) pure {
  if (key.length == 0 || key.length > 200 || !((key[0] >= 'a' && key[0] <= 'z') || (key[0] >= 'A' && key[0] <= 'Z')))
    return false;
  return key.all!(c => isAlnum(c) || c == '.' || c == '_' || c == '-');
}

/// Property keys that are attributes of a destination and cannot be
/// additional properties (case insensitive, SAP names).
enum string[] reservedPropertyKeys = [
    "name", "type", "url", "authentication", "proxytype", "user", "password", "clientid", "clientsecret",
    "tokenserviceurl", "tokenserviceuser", "tokenservicepassword", "keystorelocation", "truststorelocation",
    "cloudconnectorlocationid", "description"
  ];

bool isReservedPropertyKey(string key) pure {
  return reservedPropertyKeys.canFind(key.toLower);
}

/// "key=value" → [key, value] (blanks around the key trimmed); null if there is no "=".
string[] splitProperty(string line) pure {
  auto eq = line.indexOf('=');
  if (eq <= 0)
    return null;
  return [line[0 .. eq].strip, line[eq + 1 .. $]];
}

/// Validated, de-duplicated (the last value of a key wins) "key=value" lines in input order.
string[] normalizeProperties(const string[] lines) {
  string[] keys;
  string[string] values;
  foreach (l; lines) {
    auto line = l.strip;
    if (line.length == 0 || line.startsWith("#"))
      continue;
    auto kv = splitProperty(line);
    if (kv is null)
      throw DstException.invalid("error.invalidProperty", line);
    if (!isValidPropertyKey(kv[0]))
      throw DstException.invalid("error.invalidPropertyKey", kv[0]);
    if (isReservedPropertyKey(kv[0]))
      throw DstException.invalid("error.reservedProperty", kv[0]);
    if (kv[1].length > 4000)
      throw DstException.invalid("error.tooLong", "@field.properties", "4000");
    if (kv[0] !in values)
      keys ~= kv[0];
    values[kv[0]] = kv[1].strip;
  }
  if (keys.length > 100)
    throw DstException.invalid("error.tooManyValues", "@field.properties", "100");
  return keys.map!(k => k ~ "=" ~ values[k]).array;
}

/// Lines → map (later lines win).
string[string] propertyMap(const string[] lines) {
  string[string] m;
  foreach (l; lines) {
    auto kv = splitProperty(l);
    if (kv !is null)
      m[kv[0]] = kv[1];
  }
  return m;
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

///
unittest {
  assert(isValidName("ERP_Backend-1") && !isValidName("-x") && !isValidName("a b") && !isValidName("a.b"));
  assert(failsWith(DstErrorKind.invalid, () { requireName("a/b"); }));
  assert(urlScheme("HTTPS://x") == "https" && urlHost("https://u:p@erp.example.com:8443/x?y") == "erp.example.com");
  assert(urlHost("http://[::1]:80/") == "::1" && urlHost("ldap://dir") == "dir");
  assert(isValidUrl("https://api.example.com/v1", ["http", "https"]) && !isValidUrl("ftp://x", ["http", "https"]));
  assert(!isValidUrl("https://", ["https"]) && !isValidUrl("https://a b", ["https"]));
  assert(failsWith(DstErrorKind.invalid, () { requireUrl("mailto:x", "url", ["https"]); }));
  assert(isValidAddress("mail.example.com:25") && isValidAddress("[::1]:22") && !isValidAddress("x:") && !isValidAddress("x:99999"));
  assert(normalizeProperties(["sap-client = 100", "", "# comment", "sap-client=200", "a.b=x=y"]) == ["sap-client=200", "a.b=x=y"]);
  assert(failsWith(DstErrorKind.invalid, () { normalizeProperties(["URL=x"]); }), "reserved");
  assert(failsWith(DstErrorKind.invalid, () { normalizeProperties(["novalue"]); }));
  assert(failsWith(DstErrorKind.invalid, () { normalizeProperties(["1x=y"]); }));
  assert(propertyMap(["a=1", "b=2", "a=3"]) == ["a": "3", "b": "2"]);
  assert(isValidEmail("ops@example.com") && !isValidEmail("ops@example") && !isValidEmail("a b@x.com"));
}
