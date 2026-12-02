/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules of the responsibility objects: short codes, business object
/// types and namespaces, user references of agents, e-mail addresses and
/// the attributes of a business object (a flat JSON object).
module uim.platform.responsibility.domain.types.names;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// Short code of categories, team types and functions: 1-16 of [A-Z0-9_-],
/// starting with a letter ("FIN", "CC_TEAM", "APPR").
bool isValidCode(string code) pure {
  if (code.length == 0 || code.length > 16)
    return false;
  foreach (i, c; code) {
    auto upper = c >= 'A' && c <= 'Z';
    if (i == 0 && !upper)
      return false;
    if (!upper && !(c >= '0' && c <= '9') && c != '_' && c != '-')
      return false;
  }
  return true;
}

/// "" or a valid code (upper case is applied by the use cases).
void requireOptionalCode(string code, string field = "code") {
  if (code.length && !isValidCode(code))
    throw RspException.invalid("error.invalidCode", "@field." ~ field, code);
}

/// Technical type of a business object: dot separated segments of a letter
/// followed by letters, digits or "_" ("PurchaseOrder", "sap.mm.PurchaseOrder").
bool isValidObjectType(string type) pure {
  if (type.length == 0 || type.length > 128)
    return false;
  foreach (segment; type.split(".")) {
    if (segment.length == 0)
      return false;
    foreach (i, c; segment) {
      auto letter = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z');
      if (i == 0 && !letter)
        return false;
      if (!letter && !(c >= '0' && c <= '9') && c != '_')
        return false;
    }
  }
  return true;
}

void requireObjectType(string type, string field = "objectType") {
  if (!isValidObjectType(type))
    throw RspException.invalid("error.invalidObjectType", "@field." ~ field, type);
}

/// "" or a namespace in the form of an object type ("com.sap.procurement").
void requireOptionalNamespace(string namespace_) {
  if (namespace_.length && !isValidObjectType(namespace_))
    throw RspException.invalid("error.invalidObjectType", "@field.namespace", namespace_);
}

/// A user reference of an agent (user id of the identity provider or an
/// e-mail address): 1-256 printable characters without blanks.
bool isValidUserRef(string user) pure {
  if (user.length == 0 || user.length > 256)
    return false;
  foreach (c; user)
    if (c <= 0x20 || c == 0x7f || c == ',' || c == ';')
      return false;
  return true;
}

void requireUserRef(string user, string field = "userId") {
  if (!isValidUserRef(user))
    throw RspException.invalid("error.invalidUser", "@field." ~ field, user);
}

/// "" or a plausible e-mail address (one @, a dot in the domain, no spaces).
void requireEmail(string email, string field = "email") {
  auto e = email.strip;
  if (e.length == 0)
    return;
  auto at = e.indexOf('@');
  if (at <= 0 || at != e.lastIndexOf('@') || !e[at + 1 .. $].canFind('.') || e.canFind(' ') || e[$ - 1] == '.'
    || e.length > 254)
    throw RspException.invalid("error.invalidEmail", email);
}

/// The attributes of a business object: "" or a flat JSON object whose
/// values are strings, numbers or booleans ({"companyCode": "1000",
/// "amount": 25000}). Returns the parsed object (empty for "").
Json parseAttributes(string text, string field = "attributes") @trusted {
  auto t = text.strip;
  if (t.length == 0)
    return Json.emptyObject;
  if (t.length > 16_384)
    throw RspException.invalid("error.tooLong", "@field." ~ field, "16384");
  Json j;
  try
    j = parseJsonString(t);
  catch (Exception)
    throw RspException.invalid("error.invalidAttributes", "@field." ~ field);
  if (j.type != Json.Type.object)
    throw RspException.invalid("error.invalidAttributes", "@field." ~ field);
  foreach (string key, value; j) {
    if (key.length == 0 || key.length > 64)
      throw RspException.invalid("error.invalidAttributes", "@field." ~ field);
    if (value.type != Json.Type.string && value.type != Json.Type.int_ && value.type != Json.Type.float_
      && value.type != Json.Type.bool_)
      throw RspException.invalid("error.invalidAttributes", "@field." ~ field);
  }
  return j;
}

/// The text of an attribute value ("" if missing; numbers and booleans as text).
string attributeText(Json attributes, string name) @trusted {
  if (attributes.type != Json.Type.object || name !in attributes)
    return "";
  auto v = attributes[name];
  switch (v.type) {
  case Json.Type.string:
    return v.get!string;
  case Json.Type.int_:
    return v.get!long.to!string;
  case Json.Type.float_:
    return v.get!double.to!string;
  case Json.Type.bool_:
    return v.get!bool ? "true" : "false";
  default:
    return "";
  }
}

///
unittest {
  assert(isValidCode("FIN") && isValidCode("CC_TEAM") && isValidCode("A1-B") && !isValidCode("fin") && !isValidCode("1A"));
  assert(!isValidCode("") && !isValidCode("ABCDEFGHIJKLMNOPQ"));
  assert(isValidObjectType("PurchaseOrder") && isValidObjectType("sap.mm.PurchaseOrder") && !isValidObjectType("a..b"));
  assert(!isValidObjectType("1abc") && !isValidObjectType("a-b") && !isValidObjectType(""));
  assert(isValidUserRef("ada@example.com") && isValidUserRef("P000123") && !isValidUserRef("a b") && !isValidUserRef(""));
  assert(failsWith(RspErrorKind.invalid, () { requireEmail("ada@example"); }));
  requireEmail("ada@example.com");
  auto a = parseAttributes(`{"companyCode": "1000", "amount": 25000, "urgent": true}`);
  assert(attributeText(a, "amount") == "25000" && attributeText(a, "urgent") == "true" && attributeText(a, "x") == "");
  assert(parseAttributes("").length == 0);
  assert(failsWith(RspErrorKind.invalid, () { parseAttributes("[1]"); }));
  assert(failsWith(RspErrorKind.invalid, () { parseAttributes(`{"a": {"b": 1}}`); }));
  requireOptionalCode("");
  assert(failsWith(RspErrorKind.invalid, () { requireOptionalCode("x y"); }));
}
