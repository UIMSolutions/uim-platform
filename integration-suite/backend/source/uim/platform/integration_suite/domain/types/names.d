/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules: versions, API base paths, endpoint addresses, topics and
/// topic patterns of the event mesh, webhook URLs, labels and e-mail
/// addresses.
module uim.platform.integration_suite.domain.types.names;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// "1", "1.0", "1.0.3" (each part 1-6 digits).
bool isValidVersion(string v) pure {
  auto parts = v.split('.');
  if (parts.length == 0 || parts.length > 3)
    return false;
  foreach (p; parts)
    if (p.length == 0 || p.length > 6 || !p.all!(c => c >= '0' && c <= '9'))
      return false;
  return true;
}

/// A version ("" → "1.0.0"; throws invalid).
string normalizeVersion(string v, string field = "version") {
  auto t = v.strip;
  if (t.length == 0)
    return "1.0.0";
  if (!isValidVersion(t))
    throw IsuException.invalid("error.invalidVersion", "@field." ~ field, v);
  return t;
}

/// The next patch version ("1.0.3" → "1.0.4", "2" → "2.0.1").
string nextPatchVersion(string v) {
  auto parts = normalizeVersion(v).split('.');
  while (parts.length < 3)
    parts ~= "0";
  parts[2] = (parts[2].to!long + 1).to!string;
  return parts.join(".");
}

/// An API base path: "/" followed by segments of [A-Za-z0-9._~-] separated
/// by "/", no trailing slash, at most 200 characters ("/sales/orders/v1").
bool isValidBasePath(string path) pure {
  if (path.length < 2 || path.length > 200 || path[0] != '/' || path[$ - 1] == '/')
    return false;
  foreach (segment; path[1 .. $].split('/')) {
    if (segment.length == 0)
      return false;
    foreach (c; segment) {
      auto ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '_'
        || c == '~' || c == '-';
      if (!ok)
        return false;
    }
  }
  return true;
}

/// A base path in canonical form (leading slash added; throws invalid).
string normalizeBasePath(string path) {
  auto p = path.strip;
  if (p.length && p[0] != '/')
    p = "/" ~ p;
  if (!isValidBasePath(p))
    throw IsuException.invalid("error.invalidBasePath", path);
  return p;
}

/// An endpoint address of an adapter or an API target: a URL with a scheme
/// ("https://…", "sftp://…", "jms://queue", "mailto:…") or a path ("/orders");
/// no blanks, at most 1024 characters.
bool isValidEndpoint(string address) pure {
  if (address.length == 0 || address.length > 1024 || address.canFind(' '))
    return false;
  if (address[0] == '/')
    return true;
  auto colon = address.indexOf(':');
  if (colon <= 0)
    return false;
  foreach (c; address[0 .. colon])
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '+' || c == '-'
        || c == '.'))
      return false;
  return colon < cast(long) address.length - 1;
}

/// "" or a valid endpoint (throws invalid).
void requireOptionalEndpoint(string address, string field) {
  if (address.length && !isValidEndpoint(address))
    throw IsuException.invalid("error.invalidEndpoint", "@field." ~ field, address);
}

/// An http(s) URL without blanks (webhooks, API targets).
bool isValidWebhookUrl(string url) pure {
  return url.length > 8 && url.length <= 1024 && !url.canFind(' ')
    && (url.startsWith("https://") || url.startsWith("http://"));
}

void requireWebhookUrl(string url) {
  if (!isValidWebhookUrl(url))
    throw IsuException.invalid("error.invalidUrl", url);
}

private bool isTopicChar(char c) pure {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '_'
    || c == '-';
}

/// A topic of the event mesh: levels of [A-Za-z0-9._-] separated by "/"
/// ("sales/order/created/v1"), at most 250 characters, no wildcards.
bool isValidTopic(string topic) pure {
  if (topic.length == 0 || topic.length > 250)
    return false;
  foreach (level; topic.split('/'))
    if (level.length == 0 || !level.all!(c => isTopicChar(cast(char) c)))
      return false;
  return true;
}

/// A topic pattern of a subscription: like a topic, and a level may be "*"
/// (exactly one level) or — as the last level — ">" (one or more levels):
/// "sales/order/*/v1", "sales/>".
bool isValidTopicPattern(string pattern) pure {
  if (pattern.length == 0 || pattern.length > 250)
    return false;
  auto levels = pattern.split('/');
  foreach (i, level; levels) {
    if (level == "*")
      continue;
    if (level == ">") {
      if (i != levels.length - 1)
        return false;
      continue;
    }
    if (level.length == 0 || !level.all!(c => isTopicChar(cast(char) c)))
      return false;
  }
  return true;
}

/// Does the topic match the pattern?
bool topicMatches(string pattern, string topic) pure {
  auto p = pattern.split('/');
  auto t = topic.split('/');
  foreach (i, level; p) {
    if (level == ">")
      return t.length > i;
    if (i >= t.length)
      return false;
    if (level != "*" && level != t[i])
      return false;
  }
  return p.length == t.length;
}

/// At most 20 labels of 1-64 characters.
void requireLabels(const string[] labels) {
  if (labels.length > 20)
    throw IsuException.invalid("error.tooManyLabels", "20");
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
    throw IsuException.invalid("error.invalidEmail", email);
}

///
unittest {
  assert(isValidVersion("1") && isValidVersion("1.0.3") && !isValidVersion("1..2") && !isValidVersion("v1"));
  assert(normalizeVersion("") == "1.0.0" && nextPatchVersion("1.0.3") == "1.0.4" && nextPatchVersion("2") == "2.0.1");
  assert(failsWith(IsuErrorKind.invalid, () { normalizeVersion("1.x"); }));
  assert(isValidBasePath("/sales/orders/v1") && !isValidBasePath("/sales/") && !isValidBasePath("/a b"));
  assert(normalizeBasePath("orders") == "/orders");
  assert(failsWith(IsuErrorKind.invalid, () { normalizeBasePath("//x"); }));
  assert(isValidEndpoint("https://s4.example.com/sap/opu") && isValidEndpoint("sftp://files.example.com/in")
    && isValidEndpoint("/orders") && isValidEndpoint("jms:orders") && !isValidEndpoint("orders")
    && !isValidEndpoint("http:"));
  assert(isValidWebhookUrl("https://hooks.example.com/isu") && !isValidWebhookUrl("ftp://x.example.com"));
  assert(isValidTopic("sales/order/created/v1") && !isValidTopic("sales/*/created") && !isValidTopic("a//b"));
  assert(isValidTopicPattern("sales/order/*/v1") && isValidTopicPattern("sales/>") && !isValidTopicPattern("sales/>/x"));
  assert(topicMatches("sales/order/*/v1", "sales/order/created/v1") && !topicMatches("sales/order/*/v1", "sales/order/v1"));
  assert(topicMatches("sales/>", "sales/order/created") && !topicMatches("sales/>", "sales"));
  assert(topicMatches("sales/order", "sales/order") && !topicMatches("sales/order", "sales/order/x"));
  assert(isValidEmail("ops@example.com") && !isValidEmail("ops@example") && !isValidEmail("a b@x.com"));
  assert(failsWith(IsuErrorKind.invalid, () { requireLabels(new string[21]); }));
}
