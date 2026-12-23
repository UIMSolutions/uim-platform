/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Reading and writing single elements of a FHIR JSON document by path:
///
///   period.start                 a member
///   name[0].family               a member of the first entry of a list
///   telecom[system=phone].value  … of the first entry with that member
///   participant[individual~Practitioner/].individual.reference
///                                … of the first entry whose reference has that type
///
/// The functions return new documents, never modifying the given one. Elements
/// of the wrong JSON type (an object instead of a list, …) are refused.
module uim.platform.health_fhir.application.services.fhir_paths;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

struct PathSegment {
  string name;
  bool list;
  string key; /// selector member ("" = the entry itself)
  string value; /// selector value ("" with an index selector)
  bool reference; /// value is the start of key.reference
}

PathSegment[] parsePath(string path) pure {
  PathSegment[] segments;
  size_t at;
  while (at < path.length) {
    size_t end = at, depth;
    for (; end < path.length && (depth > 0 || path[end] != '.'); end++)
      depth += path[end] == '[' ? 1 : path[end] == ']' ? -1 : 0;
    auto part = path[at .. end];
    PathSegment s;
    auto open = part.indexOf('[');
    s.name = open < 0 ? part : part[0 .. open];
    if (open >= 0) {
      s.list = true;
      auto selector = part[open + 1 .. $ - 1];
      auto eq = selector.indexOf('='), tilde = selector.indexOf('~');
      if (eq > 0) {
        s.key = selector[0 .. eq];
        s.value = selector[eq + 1 .. $];
      } else if (tilde >= 0) {
        s.reference = true;
        s.key = selector[0 .. tilde];
        s.value = selector[tilde + 1 .. $];
      }
    }
    segments ~= s;
    at = end + 1;
  }
  return segments;
}

private Exception wrongType(string element) {
  return HealthFhirException.invalid("error.fhirType", element);
}

private Json[] entriesOf(Json node, string name) @trusted {
  if (node[name].type != Json.Type.array)
    throw wrongType(name);
  return node[name].get!(Json[]);
}

private string memberText(Json node, string key) {
  return node.isObject && key in node && node[key].type == Json.Type.string ? node[key].get!string : "";
}

/// Index of the selected entry (-1 = none).
private long selected(Json[] entries, const PathSegment s) {
  if (!s.reference && s.key.length == 0)
    return entries.length ? 0 : -1;
  foreach (i, e; entries) {
    if (!e.isObject)
      throw wrongType(s.name);
    if (!s.reference) {
      if (memberText(e, s.key) == s.value)
        return i;
    } else {
      auto target = s.key.length ? (s.key in e ? e[s.key] : Json.undefined) : e;
      if (memberText(target, "reference").startsWith(s.value))
        return i;
    }
  }
  return -1;
}

/// The element at a path, or Json.undefined.
Json elementAt(Json node, string path) {
  return elementAt(node, parsePath(path));
}

private Json elementAt(Json node, const PathSegment[] path) {
  if (path.length == 0)
    return node;
  auto s = path[0];
  if (!node.isObject)
    throw wrongType(s.name);
  if (s.name !in node)
    return Json.undefined;
  if (!s.list) {
    if (node[s.name].type == Json.Type.array && path.length > 1)
      throw wrongType(s.name);
    return elementAt(node[s.name], path[1 .. $]);
  }
  auto entries = entriesOf(node, s.name);
  auto i = selected(entries, s);
  return i < 0 ? Json.undefined : elementAt(entries[i], path[1 .. $]);
}

/// The document with the element at the path set (missing parents are created).
Json withElement(Json node, string path, Json value) {
  return withElement(node, parsePath(path), value);
}

private Json withElement(Json node, const PathSegment[] path, Json value) @trusted {
  if (path.length == 0)
    return value;
  auto result = node.isObject ? node.clone : Json.emptyObject;
  auto s = path[0];
  if (!s.list) {
    result[s.name] = withElement(s.name in result ? result[s.name] : Json.undefined, path[1 .. $], value);
    return result;
  }
  auto entries = s.name in result ? entriesOf(result, s.name).dup : null;
  auto i = selected(entries, s);
  if (i < 0) {
    auto entry = !s.reference && s.key.length ? Json([s.key: Json(s.value)]) : Json.emptyObject;
    entries = s.reference ? [entry] ~ entries : entries ~ [entry];
    i = s.reference ? 0 : entries.length - 1;
  }
  entries[i] = withElement(entries[i], path[1 .. $], value);
  result[s.name] = Json(entries);
  return result;
}

/// The document without the element at the path; parents that become empty go too.
Json withoutElement(Json node, string path) {
  auto r = withoutElement(node, parsePath(path));
  return r.isObject ? r : Json.emptyObject;
}

private Json withoutElement(Json node, const PathSegment[] path) @trusted {
  if (path.length == 0)
    return Json.undefined;
  auto s = path[0];
  if (!node.isObject || s.name !in node)
    return node;
  auto result = node.clone;
  if (!s.list) {
    auto rest = withoutElement(result[s.name], path[1 .. $]);
    if (isEmptyElement(rest))
      result.remove(s.name);
    else
      result[s.name] = rest;
  } else {
    auto entries = entriesOf(result, s.name).dup;
    auto i = selected(entries, s);
    if (i < 0)
      return node;
    auto rest = withoutElement(entries[i], path[1 .. $]);
    if (isEmptyElement(rest))
      entries = entries[0 .. i] ~ entries[i + 1 .. $];
    else
      entries[i] = rest;
    if (entries.length)
      result[s.name] = Json(entries);
    else
      result.remove(s.name);
  }
  return result;
}

private bool isEmptyElement(Json j) {
  return j.type == Json.Type.undefined || j.type == Json.Type.null_ || ((j.isObject || j.type == Json.Type.array) && j.length == 0);
}

/// The document without the variants of a choice element ("onset" → onsetDateTime, onsetString, …).
Json withoutChoice(Json node, string prefix) @trusted {
  auto result = Json.emptyObject;
  foreach (string key, value; node) {
    auto name = key.startsWith("_") ? key[1 .. $] : key;
    if (!(name.length > prefix.length && name.startsWith(prefix) && name[prefix.length] >= 'A' && name[prefix.length] <= 'Z'))
      result[key] = value;
  }
  return result;
}

///
unittest {
  auto j = parseJsonString(`{"name":[{"family":"L","use":"official"}],"telecom":[{"system":"email","value":"e"}],
    "participant":[{"individual":{"reference":"RelatedPerson/r"}},{"individual":{"reference":"Practitioner/p"}}]}`);
  assert(elementAt(j, "name[0].family").get!string == "L" && elementAt(j, "period.start").type == Json.Type.undefined);
  assert(elementAt(j, "telecom[system=email].value").get!string == "e");
  enum doctor = "participant[individual~Practitioner/].individual";
  assert(elementAt(j, doctor ~ ".reference").get!string == "Practitioner/p");
  auto w = withElement(j, "telecom[system=phone].value", Json("1"));
  assert(w["telecom"].length == 2 && j["telecom"].length == 1, "the given document stays as it is");
  assert(elementAt(w, "telecom[system=phone].value").get!string == "1");
  w = withoutElement(w, "telecom[system=phone]");
  assert(w == j);
  w = withoutElement(w, doctor);
  assert(w["participant"].length == 1 && elementAt(w, doctor).type == Json.Type.undefined);
  w = withElement(w, doctor, Json(["reference": Json("Practitioner/q")]));
  assert(w["participant"].length == 2 && w["participant"][1]["individual"]["reference"].get!string == "RelatedPerson/r");
  assert(withoutElement(parseJsonString(`{"period":{"start":"x"}}`), "period.start").length == 0);
  assert(withoutChoice(parseJsonString(`{"onsetAge":{"value":3},"onset":1,"code":2}`), "onset").length == 2);
  assert(failsWith(HealthFhirErrorKind.invalid, () { elementAt(parseJsonString(`{"name":{"family":"x"}}`), "name[0].family"); }));
}
