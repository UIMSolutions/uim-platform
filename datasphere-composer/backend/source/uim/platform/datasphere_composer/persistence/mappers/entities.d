/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity ↔ record mapping, derived from the entity declarations at
/// compile time (a new attribute is persisted without further code):
///
///   string, bool, int, long       as is
///   string enums                  their value
///   typed ids (…Id)               their value
///   string[]                      array of strings
///   value object arrays           array of their records (toRecord/fromRecord)
///   double                        as is
///   name_ (D keywords)            "name"
///
/// Reading is tolerant: missing or unknown values keep their defaults.
module uim.platform.datasphere_composer.persistence.mappers.entities;

import std.traits : FieldNameTuple;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

private enum string[] auditAttributes = ["tenantId", "id", "createdBy", "createdAt", "updatedBy", "updatedAt"];

/// Record key of an attribute ("scope_" → "scope").
string recordKey(string attribute) pure {
  return attribute.length > 1 && attribute[$ - 1] == '_' ? attribute[0 .. $ - 1] : attribute;
}

private enum bool persisted(string name) = !auditAttributes.canFind(name);

private enum bool isTypedId(M) = is(M == struct) && __traits(hasMember, M, "value");

/// Arrays of value objects with toRecord() / static fromRecord(Json) (e.g. findings).
private template isRecordArray(M) {
  static if (is(M : V[], V) && is(V == struct))
    enum bool isRecordArray = __traits(hasMember, V, "toRecord") && __traits(hasMember, V, "fromRecord");
  else
    enum bool isRecordArray = false;
}

Json entityToRecord(E)(const E e) @trusted {
  auto d = auditRecord(e);
  static foreach (name; FieldNameTuple!E) {
    static if (persisted!name) {
      {
        alias M = typeof(__traits(getMember, E, name));
        enum key = recordKey(name);
        auto v = __traits(getMember, e, name);
        static if (is(M == enum))
          d[key] = cast(string) v;
        else static if (is(M == string) || is(M == bool) || is(M == int) || is(M == long) || is(M == double))
          d[key] = v;
        else static if (is(M == string[]))
          d[key] = textsRecord(v);
        else static if (isRecordArray!M) {
          auto a = Json.emptyArray;
          foreach (item; v)
            a ~= item.toRecord();
          d[key] = a;
        } else static if (isTypedId!M)
          d[key] = v.value;
        else
          static assert(false, "cannot persist " ~ E.stringof ~ "." ~ name ~ " of type " ~ M.stringof);
      }
    }
  }
  return d;
}

E recordToEntity(E, TId)(Json d) @trusted {
  E e;
  readAudit!(E, TId)(e, d);
  static foreach (name; FieldNameTuple!E) {
    static if (persisted!name) {
      {
        alias M = typeof(__traits(getMember, E, name));
        enum key = recordKey(name);
        auto fallback = __traits(getMember, E.init, name);
        static if (is(M == enum))
          __traits(getMember, e, name) = domainEnumOr!M(textField(d, key), fallback);
        else static if (is(M == string))
          __traits(getMember, e, name) = key in d ? textField(d, key) : fallback;
        else static if (is(M == bool))
          __traits(getMember, e, name) = boolField(d, key, fallback);
        else static if (is(M == int))
          __traits(getMember, e, name) = cast(int) longField(d, key, fallback);
        else static if (is(M == long))
          __traits(getMember, e, name) = longField(d, key, fallback);
        else static if (is(M == double))
          __traits(getMember, e, name) = doubleField(d, key, fallback);
        else static if (is(M == string[]))
          __traits(getMember, e, name) = key in d ? textsField(d, key) : fallback.dup;
        else static if (isRecordArray!M) {
          alias V = typeof(M.init[0]);
          V[] items;
          foreach (o; objectsField(d, key))
            items ~= V.fromRecord(o);
          __traits(getMember, e, name) = items;
        } else static if (isTypedId!M)
          __traits(getMember, e, name) = M(textField(d, key));
        else
          static assert(false, "cannot read " ~ E.stringof ~ "." ~ name ~ " of type " ~ M.stringof);
      }
    }
  }
  return e;
}


///
unittest {
  UnificationRule r;
  r.id = UnificationRuleId("r1");
  r.tenantId = TenantId("t");
  r.name = "E-mail";
  r.unique_ = true;
  r.model = UnificationModel.probabilistic;
  r.identifierAttributes = ["email"];
  r.priority = 7;
  r.createdAt = 42L.toSysTime;
  auto doc = entityToRecord(r);
  assert(doc["model"].get!string == "probabilistic" && doc["priority"].get!long == 7 && doc["unique"].get!bool, doc.toString);
  auto back = recordToEntity!(UnificationRule, UnificationRuleId)(doc);
  assert(back.id == r.id && back.tenantId == r.tenantId && back.createdAt.toStdTime == 42);
  assert(back.model == UnificationModel.probabilistic && back.identifierAttributes == ["email"] && back.matchThreshold == 90);
  CompositionRun run;
  run.findings = [Finding(FindingSeverity.error, "noRules", "rule", "", [])];
  run.runLog = ["started"];
  auto rd = entityToRecord(run);
  assert(rd["findings"].length == 1 && rd["runLog"].length == 1);
  assert(recordToEntity!(CompositionRun, CompositionRunId)(rd).findings == run.findings);
  // tolerant reading: unknown enum values and missing members keep the defaults; doubles read as integers
  auto bad = Json(["id": Json("x"), "model": Json("fuzzy"), "priority": Json(3.0)]);
  auto read = recordToEntity!(UnificationRule, UnificationRuleId)(bad);
  assert(read.model == UnificationModel.deterministic && read.priority == 3 && read.triggerMerge);
}
