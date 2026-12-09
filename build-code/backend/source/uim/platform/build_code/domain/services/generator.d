/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The Joule generator (deterministic simulation): turns a prompt such as
///
///   "Books with title, author, price and stock; Authors with name and birth date"
///
/// into CAP artifacts. Each clause (separated by ";", "." or new lines)
/// names an entity and its fields after "with" / "having" / "mit"; fields
/// are separated by "," / "and" / "und". Field types follow their names
/// (price → Decimal, date → Date, count → Integer, is… → Boolean, …); a
/// field named like another entity becomes an association.
module uim.platform.build_code.domain.services.generator;

import std.uni : isAlpha, isAlphaNum, toLower, toUpper;
import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct GeneratedField {
  string name; /// camelCase
  string type; /// CDS type, or the target entity of an association
  bool association;
}

struct GeneratedEntity {
  string name; /// plural, PascalCase ("Books")
  GeneratedField[] fields;
}

struct GenerationOutput {
  bool ok;
  string artifact;
  string result;
  string[] entities;
  long tokens;
}

private string capitalized(string s) pure {
  import std.utf : stride;

  if (s.length == 0)
    return s;
  auto n = stride(s, 0);
  return s[0 .. n].toUpper ~ s[n .. $];
}

/// "book" → "Books", "category" → "Categories", "Books" → "Books"
string entityName(string word) pure {
  auto w = word.strip.toLower;
  if (w.length == 0)
    return "";
  if (!w.endsWith("s")) {
    if (w.endsWith("y") && w.length > 1 && !"aeiou".canFind(w[$ - 2]))
      w = w[0 .. $ - 1] ~ "ies";
    else
      w ~= "s";
  }
  return capitalized(w);
}

/// "Books" → "Book", "Categories" → "Category"
string singularOf(string plural) pure {
  if (plural.endsWith("ies"))
    return plural[0 .. $ - 3] ~ "y";
  if (plural.endsWith("s"))
    return plural[0 .. $ - 1];
  return plural;
}

/// "release date" → "releaseDate"
string fieldName(string words) pure {
  string name;
  foreach (i, w; words.toLower.splitter!(c => !isAlphaNum(c)).filter!(w => w.length).array)
    name ~= i == 0 ? w : capitalized(w);
  return name;
}

/// The CDS type of a field by its name.
string fieldType(string name) pure {
  auto n = name.toLower;
  foreach (k; ["price", "amount", "cost", "total", "salary", "fee", "budget"])
    if (n.canFind(k))
      return "Decimal(10, 2)";
  if ((n.endsWith("at") && n.length > 2 && n != "format") || n.canFind("timestamp"))
    return "Timestamp";
  if (n.canFind("date") || n == "birthday")
    return "Date";
  foreach (k; ["count", "quantity", "stock", "number", "age", "year", "pages", "rating"])
    if (n.canFind(k))
      return "Integer";
  if ((n.startsWith("is") && n.length > 2 && n != "isbn") || ["active", "enabled", "available", "approved"].canFind(n))
    return "Boolean";
  if (n.canFind("email"))
    return "String(254)";
  foreach (k; ["description", "text", "comment", "notes", "summary"])
    if (n.canFind(k))
      return "LargeString";
  return "String(100)";
}

/// The entities of a prompt (empty if it names none).
GeneratedEntity[] parsePrompt(string prompt) {
  GeneratedEntity[] entities;
  string[][] rawFields;
  foreach (clause; prompt.splitter!(c => c == ';' || c == '.' || c == '\n')) {
    auto c = " " ~ clause.strip ~ " ";
    auto lower = c.toLower;
    long at = -1;
    size_t sepLength;
    foreach (sep; [" with ", " having ", " mit ", " containing "]) {
      auto i = lower.indexOf(sep);
      if (i >= 0 && (at < 0 || i < at)) {
        at = i;
        sepLength = sep.length;
      }
    }
    if (at < 0)
      continue;
    auto head = c[0 .. at].strip.split!(ch => ch == ' ' || ch == ',' || ch == ':').filter!(w => w.length).array;
    if (head.length == 0)
      continue;
    auto name = entityName(head[$ - 1].filter!(ch => isAlpha(ch)).to!string);
    if (name.length < 2 || entities.any!(e => e.name == name))
      continue;
    string[] fields;
    foreach (part; c[at + sepLength .. $].replace(" and ", ",").replace(" und ", ",").replace(" & ", ",").split(",")) {
      auto f = fieldName(part);
      if (f.length && f != "id" && !fields.canFind(f))
        fields ~= f;
    }
    if (fields.length == 0)
      continue;
    entities ~= GeneratedEntity(name);
    rawFields ~= fields;
  }
  foreach (i, ref e; entities)
    foreach (f; rawFields[i]) {
      string target;
      foreach (o; entities)
        if (o.name != e.name && (fieldName(o.name) == f || fieldName(singularOf(o.name)) == f))
          target = o.name;
      e.fields ~= target.length ? GeneratedField(f, target, true) : GeneratedField(f, fieldType(f), false);
    }
  return entities;
}

/// "Book Shop" → "book.shop" (CDS namespace)
string cdsNamespace(string projectName) pure {
  auto s = slugOf(projectName).replace("-", ".");
  return s.length ? s : "app";
}

/// "Book Shop" → "BookShopService"
string serviceName(string projectName) pure {
  string name;
  foreach (w; slugOf(projectName).split("-"))
    name ~= capitalized(w);
  return (name.length ? name : "Catalog") ~ "Service";
}

private string dataModel(string ns, const GeneratedEntity[] entities) {
  string s = "namespace " ~ ns ~ ";\n\nusing { cuid, managed } from '@sap/cds/common';\n";
  foreach (e; entities) {
    s ~= "\nentity " ~ e.name ~ " : cuid, managed {\n";
    auto width = e.fields.map!(f => f.name.length).fold!max(size_t(0));
    foreach (f; e.fields)
      s ~= "  " ~ f.name ~ " ".replicate(width - f.name.length) ~ " : " ~ (f.association ? "Association to " ~ f.type : f.type) ~ ";\n";
    s ~= "}\n";
  }
  return s;
}

private string serviceDefinition(string ns, string service, const GeneratedEntity[] entities) {
  string s = "using { " ~ ns ~ " as db } from '../db/schema';\n\nservice " ~ service ~ " {\n";
  foreach (e; entities)
    s ~= "  entity " ~ e.name ~ " as projection on db." ~ e.name ~ ";\n";
  return s ~ "}\n";
}

private string sampleValue(const GeneratedField f, size_t row) {
  if (f.association)
    return "";
  auto n = row + 1;
  switch (f.type) {
  case "Decimal(10, 2)":
    return (n * 12).to!string ~ ".50";
  case "Integer":
    return (n * 7).to!string;
  case "Date":
    return "2026-0" ~ n.to!string ~ "-1" ~ n.to!string;
  case "Timestamp":
    return "2026-0" ~ n.to!string ~ "-1" ~ n.to!string ~ "T09:00:00Z";
  case "Boolean":
    return n % 2 ? "true" : "false";
  case "String(254)":
    return "user" ~ n.to!string ~ "@example.com";
  default:
    return capitalized(f.name) ~ " " ~ n.to!string;
  }
}

private string sampleData(string ns, const GeneratedEntity[] entities) {
  string s;
  foreach (e; entities) {
    s ~= "// db/data/" ~ ns ~ "-" ~ e.name ~ ".csv\n";
    s ~= "ID;" ~ e.fields.filter!(f => !f.association).map!(f => f.name).join(";") ~ "\n";
    foreach (row; 0 .. 3) {
      auto id = format("%08d-0000-4000-8000-%012d", row + 1, row + 1);
      s ~= id ~ ";" ~ e.fields.filter!(f => !f.association).map!(f => sampleValue(f, row)).join(";") ~ "\n";
    }
    s ~= "\n";
  }
  return s;
}

private string uiAnnotations(string service, const GeneratedEntity[] entities) {
  string s = "using " ~ service ~ " from '../../srv/service';\n";
  foreach (e; entities) {
    auto shown = e.fields.filter!(f => !f.association).take(5).array;
    s ~= "\nannotate " ~ service ~ "." ~ e.name ~ " with @(\n";
    s ~= "  UI.HeaderInfo: { TypeName: '" ~ singularOf(e.name) ~ "', TypeNamePlural: '" ~ e.name ~ "'"
      ~ (shown.length ? ", Title: { Value: " ~ shown[0].name ~ " }" : "") ~ " },\n";
    s ~= "  UI.SelectionFields: [ " ~ shown.take(2).map!(f => f.name).join(", ") ~ " ],\n";
    s ~= "  UI.LineItem: [\n" ~ shown.map!(f => "    { Value: " ~ f.name ~ " }").join(",\n") ~ "\n  ]\n);\n";
  }
  return s;
}

private string handler(string service, const GeneratedEntity[] entities) {
  string s = "const cds = require('@sap/cds');\n\nmodule.exports = class " ~ service
    ~ " extends cds.ApplicationService {\n  init() {\n    const { " ~ entities.map!(e => e.name).join(", ")
    ~ " } = this.entities;\n";
  foreach (e; entities) {
    auto required = e.fields.filter!(f => !f.association && f.type.startsWith("String")).take(1).array;
    auto numbers = e.fields.filter!(f => f.type == "Integer" || f.type.startsWith("Decimal")).take(1).array;
    s ~= "\n    this.before(['CREATE', 'UPDATE'], " ~ e.name ~ ", (req) => {\n";
    foreach (f; required)
      s ~= "      if (!req.data." ~ f.name ~ ") req.error(400, '" ~ f.name ~ " is required', '" ~ f.name ~ "');\n";
    foreach (f; numbers)
      s ~= "      if (req.data." ~ f.name ~ " < 0) req.error(400, '" ~ f.name ~ " must not be negative', '" ~ f.name ~ "');\n";
    s ~= "    });\n";
  }
  return s ~ "    return super.init();\n  }\n};\n";
}

/// Generate the artifact of a type for the prompt of a project.
GenerationOutput generateArtifact(GenerationType type, string prompt, string projectName) {
  GenerationOutput o;
  auto entities = parsePrompt(prompt);
  o.entities = entities.map!(e => e.name).array;
  auto ns = cdsNamespace(projectName);
  auto service = serviceName(projectName);
  if (entities.length == 0) {
    o.ok = false;
    o.result = "Joule found no entity in the prompt. Describe entities like: "
      ~ "\"Books with title, author and price; Authors with name and birth date\".";
  } else {
    o.ok = true;
    final switch (type) {
    case GenerationType.dataModel:
      o.artifact = "db/schema.cds";
      o.result = dataModel(ns, entities);
      break;
    case GenerationType.service:
      o.artifact = "srv/service.cds";
      o.result = serviceDefinition(ns, service, entities);
      break;
    case GenerationType.sampleData:
      o.artifact = "db/data/*.csv";
      o.result = sampleData(ns, entities);
      break;
    case GenerationType.uiPage:
      o.artifact = "app/" ~ slugOf(projectName) ~ "/annotations.cds";
      o.result = uiAnnotations(service, entities);
      break;
    case GenerationType.codeFragment:
      o.artifact = "srv/service.js";
      o.result = handler(service, entities);
      break;
    case GenerationType.fullApp:
      o.artifact = "(application)";
      o.result = "// ── db/schema.cds\n" ~ dataModel(ns, entities) ~ "\n// ── srv/service.cds\n"
        ~ serviceDefinition(ns, service, entities) ~ "\n// ── srv/service.js\n" ~ handler(service, entities)
        ~ "\n// ── app/annotations.cds\n" ~ uiAnnotations(service, entities) ~ "\n" ~ sampleData(ns, entities);
      break;
    }
  }
  o.tokens = cast(long)(prompt.split.length + o.result.split.length);
  return o;
}

///
unittest {
  assert(entityName("book") == "Books" && entityName("category") == "Categories" && entityName("Books") == "Books");
  assert(singularOf("Categories") == "Category" && fieldName("release date") == "releaseDate");
  assert(fieldType("price") == "Decimal(10, 2)" && fieldType("birthDate") == "Date" && fieldType("stock") == "Integer");
  assert(fieldType("isbn") == "String(100)" && fieldType("isActive") == "Boolean" && fieldType("createdAt") == "Timestamp");
  assert(fieldType("description") == "LargeString" && fieldType("email") == "String(254)");
  auto es = parsePrompt("Create books with title, author, price and stock; Authors with name and birth date");
  assert(es.length == 2 && es[0].name == "Books" && es[1].name == "Authors", es.map!(e => e.name).join(","));
  assert(es[0].fields[1] == GeneratedField("author", "Authors", true) && es[0].fields[2].type == "Decimal(10, 2)");
  assert(es[1].fields[1].name == "birthDate" && es[1].fields[1].type == "Date");
  auto model = generateArtifact(GenerationType.dataModel, "Books with title and author; Authors with name", "Book Shop");
  assert(model.ok && model.artifact == "db/schema.cds" && model.result.canFind("namespace book.shop;"), model.result);
  assert(model.result.canFind("entity Books : cuid, managed") && model.result.canFind("Association to Authors"));
  auto srv = generateArtifact(GenerationType.service, "Books with title", "Book Shop");
  assert(srv.result.canFind("service BookShopService") && srv.result.canFind("projection on db.Books"));
  auto csv = generateArtifact(GenerationType.sampleData, "Books with title and price", "shop");
  assert(csv.result.canFind("ID;title;price") && csv.result.canFind("12.50"), csv.result);
  assert(generateArtifact(GenerationType.uiPage, "Books with title", "shop").result.canFind("UI.LineItem"));
  assert(generateArtifact(GenerationType.codeFragment, "Books with title", "shop").result.canFind("title is required"));
  assert(generateArtifact(GenerationType.fullApp, "Bücher mit Titel und Preis", "shop").ok);
  auto none = generateArtifact(GenerationType.dataModel, "make it nice", "shop");
  assert(!none.ok && none.entities.length == 0 && none.tokens > 0);
}
