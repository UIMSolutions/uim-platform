/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: event types, regions, tags ("key=value"), e-mail addresses
/// and the destinations of the actions (HTTP(S) URLs, e-mail lists).
module uim.platform.alert_notification.domain.types.names;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

private bool isAlnum(dchar c) pure {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

/// Event type of a producer: 1-128 of [A-Za-z0-9._:-], starting with a
/// letter or digit ("DeploymentFailed", "sap.cf.app.crashed").
bool isValidEventType(string eventType) pure {
  if (eventType.length == 0 || eventType.length > 128 || !isAlnum(eventType[0]))
    return false;
  return eventType.all!(c => isAlnum(c) || c == '.' || c == '_' || c == ':' || c == '-');
}

void requireEventType(string eventType) {
  if (eventType.length == 0)
    throw AnsException.invalid("error.required", "@field.eventType");
  if (!isValidEventType(eventType))
    throw AnsException.invalid("error.invalidEventType", eventType);
}

/// Region: "" or 2-32 of [a-z0-9-] ("eu10", "us-east-1").
bool isValidRegion(string region) pure {
  return region.length == 0 || (region.length >= 2 && region.length <= 32 && isAlnum(region[0])
      && region.all!(c => (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-'));
}

void requireRegion(string region) {
  if (!isValidRegion(region))
    throw AnsException.invalid("error.invalidRegion", region);
}

/// Most tags of an event.
enum size_t maxTags = 20;

/// Key of a tag: 1-64 of [A-Za-z0-9._-] ("team", "sap.cf.space").
bool isValidTagKey(string key) pure {
  return key.length >= 1 && key.length <= 64 && isAlnum(key[0])
    && key.all!(c => isAlnum(c) || c == '.' || c == '_' || c == '-');
}

void requireTagKey(string key) {
  if (!isValidTagKey(key))
    throw AnsException.invalid("error.invalidTagKey", key);
}

/// "key=value" → key and value (blanks trimmed); false without "=" or with an invalid key.
bool splitTag(string tag, out string key, out string value) pure {
  auto eq = tag.indexOf('=');
  if (eq <= 0)
    return false;
  key = tag[0 .. eq].strip;
  value = tag[eq + 1 .. $].strip;
  return isValidTagKey(key);
}

/// Canonical tags: "key=value" with trimmed parts, unique keys (the last
/// one wins), sorted by key. Throws invalid for malformed tags.
string[] normalizeTags(const string[] tags) {
  string[string] byKey;
  foreach (t; tags) {
    if (t.strip.length == 0)
      continue;
    string key, value;
    if (!splitTag(t, key, value))
      throw AnsException.invalid("error.invalidTag", t);
    if (value.length > 256)
      throw AnsException.invalid("error.tooLong", "@field.tags", "256");
    byKey[key] = value;
  }
  if (byKey.length > maxTags)
    throw AnsException.invalid("error.tooManyTags", maxTags.to!string);
  return byKey.keys.sort.map!(k => k ~ "=" ~ byKey[k]).array;
}

/// The value of a tag ("" and false if the key is missing).
bool tagValue(const string[] tags, string key, out string value) pure {
  foreach (t; tags) {
    string k, v;
    if (splitTag(t, k, v) && k == key) {
      value = v;
      return true;
    }
  }
  return false;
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
    throw AnsException.invalid("error.invalidEmail", email);
}

/// "a@x.com, b@y.org" → ["a@x.com", "b@y.org"] (separated by commas, semicolons or blanks).
string[] emailList(string text) {
  return text.splitter!(c => c == ',' || c == ';' || c == ' ' || c == '\n').map!(s => s.strip)
    .filter!(s => s.length > 0).array;
}

/// The host of an http(s) URL ("" if the text is no http(s) URL with a host).
string urlHost(string url) pure {
  auto u = url.strip;
  string rest;
  if (u.startsWith("https://"))
    rest = u[8 .. $];
  else if (u.startsWith("http://"))
    rest = u[7 .. $];
  else
    return "";
  auto end = rest.length;
  foreach (i, c; rest)
    if (c == '/' || c == '?' || c == '#') {
      end = i;
      break;
    }
  auto authority = rest[0 .. end];
  auto at = authority.lastIndexOf('@');
  if (at >= 0)
    authority = authority[at + 1 .. $];
  auto colon = authority.lastIndexOf(':');
  auto host = colon > 0 && !authority.endsWith("]") ? authority[0 .. colon] : authority;
  if (host.length == 0 || host.canFind(' '))
    return "";
  return host.toLower;
}

///
unittest {
  assert(isValidEventType("DeploymentFailed") && isValidEventType("sap.cf.app:crashed") && !isValidEventType(".x"));
  assert(!isValidEventType("") && !isValidEventType("a b"));
  assert(failsWith(AnsErrorKind.invalid, () { requireEventType("bad type"); }));
  assert(isValidRegion("") && isValidRegion("eu10") && isValidRegion("us-east-1") && !isValidRegion("EU10"));
  assert(normalizeTags([" team = platform", "env=prod", "team=ops", ""]) == ["env=prod", "team=ops"]);
  assert(failsWith(AnsErrorKind.invalid, () { normalizeTags(["novalue"]); }));
  assert(failsWith(AnsErrorKind.invalid, () { normalizeTags(["bad key=x"]); }));
  string v;
  assert(tagValue(["env=prod", "team=ops"], "team", v) && v == "ops" && !tagValue(["env=prod"], "team", v));
  assert(isValidEmail("ops@example.com") && !isValidEmail("ops@example") && !isValidEmail("a b@x.com"));
  assert(emailList("a@x.com; b@y.org,  c@z.de") == ["a@x.com", "b@y.org", "c@z.de"]);
  assert(urlHost("https://hooks.example.com/services/T1?x=1") == "hooks.example.com");
  assert(urlHost("http://user:pw@Alerts.Example.Invalid:8443/x") == "alerts.example.invalid");
  assert(urlHost("ftp://x.com") == "" && urlHost("https://") == "" && urlHost("mailto:a@b.c") == "");
}
