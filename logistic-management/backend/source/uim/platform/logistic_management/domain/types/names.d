/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Value rules of the logistics documents: short codes (carriers,
/// locations), document numbers with their number ranges, storage bins,
/// units of measure, product ids, country codes, phone numbers, e-mail
/// addresses and quantities.
module uim.platform.logistic_management.domain.types.names;

import uim.platform.logistic_management;

mixin(ShowModule!());

@safe:

private bool isUpperAlnum(dchar c) pure {
  return (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
}

/// Short code of carriers and locations: 1-16 of [A-Z0-9_-], starting with
/// a letter ("DHL", "WH-WDF", "PORT_HH").
bool isValidCode(string code) pure {
  if (code.length == 0 || code.length > 16)
    return false;
  foreach (i, c; code) {
    auto upper = c >= 'A' && c <= 'Z';
    if (i == 0 && !upper)
      return false;
    if (!isUpperAlnum(c) && c != '_' && c != '-')
      return false;
  }
  return true;
}

/// A required code (upper case is applied by the use cases).
void requireCode(string code, string field = "code") {
  if (code.length == 0)
    throw LgmException.invalid("error.required", "@field." ~ field);
  if (!isValidCode(code))
    throw LgmException.invalid("error.invalidCode", "@field." ~ field, code);
}

/// Document number: 1-32 of [A-Z0-9-_/], starting with a letter or digit
/// ("FO-000001", "4500000123", "DL/2026/17").
bool isValidDocumentNumber(string number) pure {
  if (number.length == 0 || number.length > 32)
    return false;
  foreach (i, c; number) {
    if (i == 0 && !isUpperAlnum(c))
      return false;
    if (!isUpperAlnum(c) && c != '-' && c != '_' && c != '/')
      return false;
  }
  return true;
}

void requireDocumentNumber(string number, string field = "number") {
  if (!isValidDocumentNumber(number))
    throw LgmException.invalid("error.invalidNumber", "@field." ~ field, number);
}

/// The next number of a number range: prefix + 6 digits, one above the
/// highest number of the range in use ("FO-" with "FO-000007" → "FO-000008").
string nextDocumentNumber(string prefix, const string[] existing) pure {
  long highest;
  foreach (n; existing) {
    if (!n.startsWith(prefix))
      continue;
    auto digits = n[prefix.length .. $];
    if (digits.length == 0 || digits.length > 12 || !digits.all!(c => c >= '0' && c <= '9'))
      continue;
    auto value = digits.to!long;
    if (value > highest)
      highest = value;
  }
  return prefix ~ format("%06d", highest + 1);
}

/// Storage bin of a warehouse: 1-32 of [A-Z0-9-_.] ("A-01-02", "GI.ZONE").
bool isValidBin(string bin) pure {
  if (bin.length == 0 || bin.length > 32)
    return false;
  foreach (c; bin)
    if (!isUpperAlnum(c) && c != '-' && c != '_' && c != '.')
      return false;
  return true;
}

/// "" or a valid bin.
void requireOptionalBin(string bin, string field) {
  if (bin.length && !isValidBin(bin))
    throw LgmException.invalid("error.invalidBin", "@field." ~ field, bin);
}

/// Unit of measure: 1-8 of [A-Z0-9] ("PC", "KG", "PAL", "M3").
bool isValidUnit(string unit) pure {
  return unit.length > 0 && unit.length <= 8 && unit.all!(c => isUpperAlnum(c));
}

void requireUnit(string unit) {
  if (!isValidUnit(unit))
    throw LgmException.invalid("error.invalidUnit", unit);
}

/// Product id: 1-40 printable characters without blanks ("MAT-100", "4711").
bool isValidProduct(string product) pure {
  if (product.length == 0 || product.length > 40)
    return false;
  foreach (c; product)
    if (c <= 0x20 || c == 0x7f || c == ',' || c == ';')
      return false;
  return true;
}

void requireProduct(string product, string field = "productId") {
  if (!isValidProduct(product))
    throw LgmException.invalid("error.invalidProduct", "@field." ~ field, product);
}

/// "" or an ISO 3166 alpha-2 country code ("DE", "US").
void requireOptionalCountry(string country) {
  if (country.length && !(country.length == 2 && country.all!(c => c >= 'A' && c <= 'Z')))
    throw LgmException.invalid("error.invalidCountry", country);
}

/// "" or a phone number: digits, blanks, "+", "-", "/", "(", ")" (at most 32).
void requireOptionalPhone(string phone) {
  if (phone.length == 0)
    return;
  if (phone.length > 32 || !phone.all!(c => (c >= '0' && c <= '9') || " +-/()".canFind(c))
    || !phone.any!(c => c >= '0' && c <= '9'))
    throw LgmException.invalid("error.invalidPhone", phone);
}

/// "" or a plausible e-mail address (one @, a dot in the domain, no spaces).
void requireEmail(string email, string field = "email") {
  auto e = email.strip;
  if (e.length == 0)
    return;
  auto at = e.indexOf('@');
  if (at <= 0 || at != e.lastIndexOf('@') || !e[at + 1 .. $].canFind('.') || e.canFind(' ') || e[$ - 1] == '.'
    || e.length > 254)
    throw LgmException.invalid("error.invalidEmail", email);
}

/// A weight, volume or quantity: finite and not negative (positive if required).
void requireAmount(double value, string field, bool positive = false) {
  import std.math : isFinite;

  if (!isFinite(value) || value < 0 || (positive && value <= 0))
    throw LgmException.invalid(positive ? "error.positive" : "error.notNegative", "@field." ~ field);
  if (value > 1e12)
    throw LgmException.invalid("error.tooLarge", "@field." ~ field);
}

///
unittest {
  assert(isValidCode("DHL") && isValidCode("WH-WDF") && !isValidCode("dhl") && !isValidCode("1A") && !isValidCode(""));
  assert(failsWith(LgmErrorKind.invalid, () { requireCode(""); }));
  assert(isValidDocumentNumber("FO-000001") && isValidDocumentNumber("4500000123") && isValidDocumentNumber("DL/2026/1"));
  assert(!isValidDocumentNumber("fo-1") && !isValidDocumentNumber("-1") && !isValidDocumentNumber(""));
  assert(nextDocumentNumber("FO-", []) == "FO-000001");
  assert(nextDocumentNumber("FO-", ["FO-000007", "FO-000002", "SH-000099", "FO-X", "4711"]) == "FO-000008");
  assert(isValidBin("A-01-02") && isValidBin("GI.ZONE") && !isValidBin("a 1") && !isValidBin(""));
  requireOptionalBin("", "sourceBin");
  assert(failsWith(LgmErrorKind.invalid, () { requireOptionalBin("x y", "sourceBin"); }));
  assert(isValidUnit("PC") && isValidUnit("M3") && !isValidUnit("pc") && !isValidUnit("PALLETTES"));
  assert(isValidProduct("MAT-100") && !isValidProduct("a b") && !isValidProduct(""));
  requireOptionalCountry("DE");
  assert(failsWith(LgmErrorKind.invalid, () { requireOptionalCountry("Deu"); }));
  requireOptionalPhone("+49 (6227) 7-47474");
  assert(failsWith(LgmErrorKind.invalid, () { requireOptionalPhone("call me"); }));
  assert(failsWith(LgmErrorKind.invalid, () { requireEmail("ada@example"); }));
  requireEmail("ops@carrier.example");
  requireAmount(0, "weightKg");
  assert(failsWith(LgmErrorKind.invalid, () { requireAmount(0, "quantity", true); }));
  assert(failsWith(LgmErrorKind.invalid, () { requireAmount(-1, "weightKg"); }));
}
