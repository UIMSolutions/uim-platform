/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// FHIR R4 search over the resources of a type. The parameters look into the
/// complete document — every coding, name and identifier, not only the ones
/// shown as attributes.
///
///   string     starts with (case and accents ignored) | :exact | :contains
///   token      code | system|code | |code | system| ; :not
///   date       [eq|ne|gt|lt|ge|le|sa|eb|ap]YYYY[-MM[-DD[Thh:mm:ssZ]]]
///   reference  id | Type/id ; :Type
///   quantity   [prefix]number[|system|code]
///   any        :missing=true|false ; a,b = or ; repeated = and
module uim.platform.health_fhir.application.services.fhir_search;

import std.algorithm.mutation : SwapStrategy;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

enum FhirSearchType : string {
  string_ = "string",
  token = "token",
  date = "date",
  reference = "reference",
  quantity = "quantity"
}

struct FhirSearchParameter {
  string name;
  FhirSearchType type;
  string[] paths; /// members separated by "."; lists are searched entry by entry
  string documentation;
}

private FhirSearchParameter p(string name, FhirSearchType type, string paths) pure {
  return FhirSearchParameter(name, type, paths.split("|"));
}

/// The search parameters of a resource type (also the CapabilityStatement).
FhirSearchParameter[] searchParametersOf(string type) {
  with (FhirSearchType) {
    auto common = [p("_id", token, "id"), p("_lastUpdated", date, "meta.lastUpdated"), p("_tag", token, "meta.tag"),
      p("identifier", token, "identifier")];
    auto person = [
      p("active", token, "active"), p("name", string_, "name"), p("family", string_, "name.family"),
      p("given", string_, "name.given"), p("gender", token, "gender"), p("birthdate", date, "birthDate")
    ];
    auto contact = [
      p("telecom", token, "telecom"), p("address", string_, "address"), p("address-city", string_, "address.city"),
      p("address-postalcode", string_, "address.postalCode"), p("address-state", string_, "address.state"),
      p("address-country", string_, "address.country")
    ];
    auto subject = [p("patient", reference, "subject"), p("subject", reference, "subject")];
    switch (type) {
    case "Patient":
      return common ~ person ~ contact ~ [
        p("general-practitioner", reference, "generalPractitioner"), p("organization", reference, "managingOrganization"),
        p("death-date", date, "deceasedDateTime")
      ];
    case "Practitioner":
      return common ~ person ~ contact;
    case "Organization":
      return common ~ [p("active", token, "active"), p("name", string_, "name|alias"), p("type", token, "type"),
        p("partof", reference, "partOf")] ~ contact.filter!(c => c.name != "telecom").array;
    case "Encounter":
      return common ~ subject ~ [
        p("status", token, "status"), p("class", token, "class"), p("type", token, "type"), p("date", date, "period"),
        p("participant", reference, "participant.individual"), p("practitioner", reference, "participant.individual"),
        p("service-provider", reference, "serviceProvider"), p("reason-code", token, "reasonCode")
      ];
    case "Condition":
      return common ~ subject ~ [
        p("clinical-status", token, "clinicalStatus"), p("verification-status", token, "verificationStatus"),
        p("category", token, "category"), p("severity", token, "severity"), p("code", token, "code"),
        p("encounter", reference, "encounter"), p("onset-date", date, "onsetDateTime|onsetPeriod"),
        p("abatement-date", date, "abatementDateTime|abatementPeriod"), p("recorded-date", date, "recordedDate")
      ];
    case "Observation":
      return common ~ subject ~ [
        p("status", token, "status"), p("category", token, "category"), p("code", token, "code"),
        p("encounter", reference, "encounter"), p("performer", reference, "performer"),
        p("date", date, "effectiveDateTime|effectivePeriod|effectiveInstant"),
        p("value-quantity", quantity, "valueQuantity"), p("value-concept", token, "valueCodeableConcept"),
        p("value-string", string_, "valueString"), p("component-code", token, "component.code")
      ];
    case "Medication":
      return common ~ [
        p("status", token, "status"), p("code", token, "code"), p("form", token, "form"),
        p("manufacturer", reference, "manufacturer"), p("lot-number", token, "batch.lotNumber"),
        p("expiration-date", date, "batch.expirationDate"), p("ingredient-code", token, "ingredient.itemCodeableConcept")
      ];
    case "MedicationRequest":
      return common ~ subject ~ [
        p("status", token, "status"), p("intent", token, "intent"), p("priority", token, "priority"),
        p("code", token, "medicationCodeableConcept"), p("medication", reference, "medicationReference"),
        p("encounter", reference, "encounter"), p("requester", reference, "requester"), p("authoredon", date, "authoredOn")
      ];
    default:
      return common;
    }
  }
}

/// A parsed search.
struct FhirQuery {
  private struct Criterion {
    FhirSearchParameter parameter;
    string modifier;
    string[] values; /// alternatives
  }

  private struct SortKey {
    FhirSearchParameter parameter;
    bool descending;
  }

  private Criterion[] criteria;
  private SortKey[] sorting;
  size_t count = 50;
  size_t offset;
  bool countOnly;
  FhirParameter[] used;

  /// The patient all results must refer to, if the query names exactly one ("" otherwise).
  string patientId() const {
    foreach (c; criteria)
      if (["patient", "subject"].canFind(c.parameter.name) && (c.modifier.length == 0 || c.modifier == "Patient") && c.values.length == 1)
        return c.values[0].startsWith("Patient/") ? c.values[0]["Patient/".length .. $] : c.values[0].canFind("/") ? "" : c.values[0];
    return "";
  }

  bool matches(Json resource) const {
    return criteria.all!(c => matchesCriterion(resource, c));
  }

  /// The records in the requested order (stable; resources without a value last).
  FhirRecord[] sorted(FhirRecord[] records) const {
    foreach_reverse (s; sorting) {
      string[string] keys;
      foreach (r; records)
        keys[r.id] = sortText(r.resource, s.parameter);
      records.sort!((a, b) {
        auto x = keys[a.id], y = keys[b.id];
        if (x.length == 0 || y.length == 0)
          return x.length > 0 && y.length == 0;
        return s.descending ? x > y : x < y;
      }, SwapStrategy.stable);
    }
    return records;
  }
}

private enum string[] tokenModifiers = ["not", "missing"];
private enum string[] stringModifiers = ["exact", "contains", "missing"];

/// Parse the parameters; unknown ones are refused, or ignored if lenient.
FhirQuery parseFhirQuery(string type, const FhirParameter[] parameters, bool lenient, size_t maxCount) {
  FhirQuery q;
  q.count = min(q.count, maxCount);
  auto known = searchParametersOf(type);

  FhirSearchParameter find(string name) {
    foreach (k; known)
      if (k.name == name)
        return k;
    return FhirSearchParameter.init;
  }

  size_t whole(const FhirParameter given) {
    try
      return given.value.to!size_t;
    catch (Exception)
      throw HealthFhirException.invalid("error.searchValue", given.name, given.value);
  }

  foreach (given; parameters) {
    if (given.value.length == 0)
      continue; // FHIR: empty parameters are ignored
    switch (given.name) {
    case "_format":
    case "_pretty":
      continue;
    case "_count":
      q.count = min(whole(given), maxCount);
      if (q.count == 0)
        q.countOnly = true;
      q.used ~= given;
      continue;
    case "_offset":
      q.offset = whole(given);
      continue;
    case "_summary":
      if (given.value == "count")
        q.countOnly = true;
      else if (given.value != "false" && !lenient)
        throw HealthFhirException.invalid("error.searchValue", given.name, given.value);
      else
        continue;
      q.used ~= given;
      continue;
    case "_total":
      continue; // the total is always accurate
    case "_sort":
      foreach (key; given.value.split(",")) {
        auto descending = key.startsWith("-");
        auto parameter = find(descending ? key[1 .. $] : key);
        if (parameter.name.length && parameter.type != FhirSearchType.quantity)
          q.sorting ~= FhirQuery.SortKey(parameter, descending);
        else if (!lenient)
          throw HealthFhirException.invalid("error.searchValue", given.name, given.value);
      }
      q.used ~= given;
      continue;
    default:
      break;
    }
    auto colon = given.name.indexOf(':');
    auto parameter = find(colon < 0 ? given.name : given.name[0 .. colon]);
    auto modifier = colon < 0 ? "" : given.name[colon + 1 .. $];
    if (parameter.name.length == 0) {
      if (lenient)
        continue;
      throw HealthFhirException.invalid("error.searchParameter", given.name, type, known.map!(k => k.name).join(", "));
    }
    auto allowed = parameter.type == FhirSearchType.string_ ? stringModifiers : parameter.type == FhirSearchType.token
      ? tokenModifiers : parameter.type == FhirSearchType.reference ? "missing" ~ fhirTypes : ["missing"];
    if (modifier.length && !allowed.canFind(modifier)) // never ignored: the result would be wrong
      throw HealthFhirException.invalid("error.searchParameter", given.name, type, allowed.map!(m => parameter.name ~ ":" ~ m)
          .join(", "));
    auto criterion = FhirQuery.Criterion(parameter, modifier, splitEscaped(given.value, ','));
    if (modifier == "missing") {
      if (!["true", "false"].canFind(given.value))
        throw HealthFhirException.invalid("error.searchValue", given.name, given.value);
    } else
      foreach (value; criterion.values)
        checkValue(parameter, given.name, value);
    q.criteria ~= criterion;
    q.used ~= given;
  }
  return q;
}

/// "a,b\,c" → ["a", "b,c"]; other escapes stay for the token parser.
private string[] splitEscaped(string text, char separator) pure {
  string[] parts = [""];
  for (size_t i; i < text.length; i++) {
    if (text[i] == '\\' && i + 1 < text.length) {
      if (text[i + 1] == separator)
        parts[$ - 1] ~= separator;
      else
        parts[$ - 1] ~= text[i .. i + 2];
      i++;
    } else if (text[i] == separator)
      parts ~= "";
    else
      parts[$ - 1] ~= text[i];
  }
  return parts;
}

private string unescaped(string text) pure {
  return text.replace("\\|", "|").replace("\\$", "$").replace("\\\\", "\\");
}

private enum string[] prefixes = ["eq", "ne", "gt", "lt", "ge", "le", "sa", "eb", "ap"];

private string prefixOf(ref string value) pure {
  if (value.length > 2 && prefixes.canFind(value[0 .. 2])) {
    auto prefix = value[0 .. 2];
    value = value[2 .. $];
    return prefix;
  }
  return "eq";
}

/// "+" of a time zone arrives as a blank if the client did not encode it.
private string dateText(string value) pure {
  return value.replace(" ", "+");
}

private void checkValue(const FhirSearchParameter parameter, string name, string value) {
  auto v = value;
  prefixOf(v);
  FhirInterval i;
  if (parameter.type == FhirSearchType.date && !parseFhirTime(dateText(v), i))
    throw HealthFhirException.invalid("error.searchValue", name, value);
  if (parameter.type == FhirSearchType.quantity && !isDecimal(v.split("|")[0]))
    throw HealthFhirException.invalid("error.searchValue", name, value);
}

// ── matching ──────────────────────────────────────────────────────────────

/// The elements at a path; lists are flattened.
private Json[] elementsAt(Json node, const string[] path) @trusted {
  if (node.type == Json.Type.array)
    return node.get!(Json[]).map!(n => elementsAt(n, path)).join;
  if (path.length == 0)
    return node.type == Json.Type.undefined || node.type == Json.Type.null_ ? null : [node];
  return node.isObject && path[0] in node ? elementsAt(node[path[0]], path[1 .. $]) : null;
}

private Json[] elementsOf(Json resource, const FhirSearchParameter parameter) {
  return parameter.paths.map!(path => elementsAt(resource, path.split("."))).join;
}

/// Every text inside an element (HumanName, Address, string).
private string[] textsIn(Json node) @trusted {
  if (node.type == Json.Type.string)
    return [node.get!string];
  string[] found;
  if (node.type == Json.Type.array)
    foreach (item; node.get!(Json[]))
      found ~= textsIn(item);
  else if (node.isObject)
    foreach (string key, value; node)
      if (!["use", "extension", "type", "period"].canFind(key))
        found ~= textsIn(value);
  return found;
}

/// Lower case without accents.
private string foldedText(string text) {
  import std.uni : NFD, isMark, normalize, toLower;

  return normalize!NFD(text).filter!(c => !isMark(c)).to!string.toLower;
}

private string memberOfElement(Json node, string key) {
  return node.isObject && key in node && node[key].type == Json.Type.string ? node[key].get!string : "";
}

private bool matchesToken(Json element, string value) @trusted {
  auto parts = splitEscaped(value, '|').map!(v => unescaped(v)).array;
  auto withSystem = parts.length > 1;
  auto system = withSystem ? parts[0] : "", code = withSystem ? parts[1] : parts[0];
  bool one(string elementSystem, string elementCode) {
    if (code.length && icmp(elementCode, code) != 0)
      return false;
    return !withSystem || elementSystem == system;
  }

  if (element.type == Json.Type.string)
    return one("", element.get!string);
  if (element.type == Json.Type.bool_)
    return one("", element.get!bool ? "true" : "false");
  if (!element.isObject)
    return false;
  if ("coding" in element || "text" in element)
    return elementsAt(element, ["coding"]).any!(c => one(memberOfElement(c, "system"), memberOfElement(c, "code")));
  auto text = "code" in element ? "code" : "value"; // Coding | Identifier, ContactPoint
  return one(memberOfElement(element, "system"), memberOfElement(element, text));
}

private bool matchesDate(Json element, string value) {
  FhirInterval have = {long.min, long.max}, want;
  auto known = false;
  if (element.type == Json.Type.string)
    known = parseFhirTime(element.get!string, have);
  else {
    FhirInterval i;
    if (parseFhirTime(memberOfElement(element, "start"), i)) {
      have.low = i.low;
      known = true;
    }
    if (parseFhirTime(memberOfElement(element, "end"), i)) {
      have.high = i.high;
      known = true;
    }
  }
  auto prefix = prefixOf(value);
  if (!known || !parseFhirTime(dateText(value), want))
    return false;
  auto equal = want.low <= have.low && have.high <= want.high;
  switch (prefix) {
  case "ne":
    return !equal;
  case "gt":
    return have.high > want.high;
  case "lt":
    return have.low < want.low;
  case "ge":
    return equal || have.high > want.high;
  case "le":
    return equal || have.low < want.low;
  case "sa":
    return have.low >= want.high;
  case "eb":
    return have.high <= want.low;
  case "ap":
    auto distance = nowStdTime() - want.low;
    auto tolerance = (distance < 0 ? -distance : distance) / 10;
    return have.low < want.high + tolerance && have.high > want.low - tolerance;
  default:
    return equal;
  }
}

private bool matchesReference(Json element, string value, string modifier) {
  auto reference = memberOfElement(element, "reference");
  auto wanted = modifier.length && !value.canFind("/") ? modifier ~ "/" ~ value : value;
  if (wanted.canFind("/"))
    return reference == wanted;
  auto slash = reference.lastIndexOf('/');
  return slash >= 0 && reference[slash + 1 .. $] == wanted;
}

private bool matchesQuantity(Json element, string value) @trusted {
  auto parts = splitEscaped(value, '|');
  auto prefix = prefixOf(parts[0]);
  if (!element.isObject || "value" !in element || element["value"].type == Json.Type.string)
    return false;
  auto system = parts.length > 1 ? unescaped(parts[1]) : "", unit = parts.length > 2 ? unescaped(parts[2]) : "";
  if (system.length && memberOfElement(element, "system") != system)
    return false;
  if (unit.length && memberOfElement(element, "code") != unit && memberOfElement(element, "unit") != unit)
    return false;
  auto have = decimalText(element["value"]).to!double, want = parts[0].to!double;
  auto dot = parts[0].indexOf('.');
  auto half = 0.5 * 10.0 ^^ -(dot < 0 ? 0 : cast(int)(parts[0].length - dot - 1)); // "5.4" means 5.35 … 5.45
  auto equal = have >= want - half && have < want + half;
  switch (prefix) {
  case "ne":
    return !equal;
  case "gt":
  case "sa":
    return have > want;
  case "lt":
  case "eb":
    return have < want;
  case "ge":
    return have >= want;
  case "le":
    return have <= want;
  case "ap":
    auto tolerance = (want < 0 ? -want : want) / 10;
    return have >= want - tolerance && have <= want + tolerance;
  default:
    return equal;
  }
}

private bool matchesCriterion(Json resource, const FhirQuery.Criterion c) {
  auto elements = elementsOf(resource, c.parameter);
  if (c.modifier == "missing")
    return (elements.length == 0) == (c.values[0] == "true");
  final switch (c.parameter.type) {
  case FhirSearchType.string_:
    auto texts = elements.map!(e => textsIn(e)).join;
    if (c.modifier == "exact")
      return c.values.any!(v => texts.canFind(unescaped(v)));
    auto folded = texts.map!(t => foldedText(t)).array;
    return c.values.any!((v) {
      auto wanted = foldedText(unescaped(v));
      return folded.any!(t => c.modifier == "contains" ? t.canFind(wanted) : t.startsWith(wanted));
    });
  case FhirSearchType.token:
    auto found = c.values.any!(v => elements.any!(e => matchesToken(e, v)));
    return c.modifier == "not" ? !found : found;
  case FhirSearchType.date:
    return c.values.any!(v => elements.any!(e => matchesDate(e, v)));
  case FhirSearchType.reference:
    return c.values.any!(v => elements.any!(e => matchesReference(e, v, c.modifier)));
  case FhirSearchType.quantity:
    return c.values.any!(v => elements.any!(e => matchesQuantity(e, v)));
  }
}

private string sortText(Json resource, const FhirSearchParameter parameter) @trusted {
  auto elements = elementsOf(resource, parameter);
  if (elements.length == 0)
    return "";
  auto first = elements[0];
  if (parameter.type == FhirSearchType.date) {
    auto text = first.type == Json.Type.string ? first.get!string : memberOfElement(first, "start");
    auto start = fhirTimeStart(text);
    return start ? format("%020d", start) : "";
  }
  if (first.type == Json.Type.bool_)
    return first.get!bool ? "true" : "false";
  if (first.isObject && "family" in first)
    return foldedText(memberOfElement(first, "family") ~ " " ~ textsIn(first).join(" "));
  auto texts = textsIn(first);
  return texts.length ? foldedText(texts[0]) : "";
}

private int icmp(string a, string b) {
  import std.uni : compare = icmp;

  return compare(a, b);
}

///
unittest {
  auto ada = parseJsonString(`{"id":"p1","name":[{"family":"Lovelace","given":["Ada"]},{"family":"Müller"}],"birthDate":"1815-12-10",
    "gender":"female","identifier":[{"system":"urn:mrn","value":"42"}],"managingOrganization":{"reference":"Organization/o1"}}`);
  bool finds(string name, string value) {
    return parseFhirQuery("Patient", [FhirParameter(name, value)], false, 100).matches(ada);
  }

  assert(finds("name", "love") && finds("name", "ada") && finds("name", "mull") && !finds("name", "lace"));
  assert(finds("name:contains", "lace") && finds("name:exact", "Lovelace") && !finds("name:exact", "lovelace"));
  assert(finds("identifier", "urn:mrn|42") && finds("identifier", "42") && finds("identifier", "urn:mrn|") && !finds("identifier", "|42"));
  assert(finds("birthdate", "1815") && finds("birthdate", "lt1816") && finds("birthdate", "ge1815-12-10")
      && !finds("birthdate", "gt1815-12-10") && !finds("birthdate", "ne1815"));
  assert(finds("gender", "male,female") && finds("gender:not", "male") && finds("general-practitioner:missing", "true"));
  assert(finds("organization", "o1") && finds("organization", "Organization/o1") && !finds("organization:Patient", "o1"));
  foreach (bad; [FhirParameter("nam", "x"), FhirParameter("birthdate", "soon"), FhirParameter("name:not", "x"),
      FhirParameter("_count", "x"), FhirParameter("_sort", "nam")])
    assert(failsWith(HealthFhirErrorKind.invalid, () { parseFhirQuery("Patient", [bad], false, 100); }), bad.name);
  assert(parseFhirQuery("Patient", [FhirParameter("nam", "x")], true, 100).used.length == 0);
  auto potassium = parseJsonString(`{"code":{"coding":[{"system":"urn:a","code":"K"},{"system":"http://loinc.org","code":"2823-3"}]},
    "valueQuantity":{"value":5.42,"unit":"mmol/L","code":"mmol/L"},"effectiveDateTime":"2026-05-01T10:00:00+02:00"}`);
  bool observes(string name, string value) {
    return parseFhirQuery("Observation", [FhirParameter(name, value)], false, 100).matches(potassium);
  }

  assert(observes("code", "http://loinc.org|2823-3") && observes("code", "K") && !observes("code", "urn:b|K"));
  assert(observes("value-quantity", "5.4") && observes("value-quantity", "gt5.1||mmol/L") && !observes("value-quantity", "gt5.1||mg"));
  assert(observes("date", "2026-05-01") && observes("date", "2026-05-01T10:00:00 02:00") && observes("date", "sa2026-04"));
  assert(parseFhirQuery("Observation", [FhirParameter("patient", "Patient/p1")], false, 100).patientId == "p1");
}
