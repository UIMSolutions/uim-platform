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
module uim.platform.situation_automation.persistence.mappers.entities;

import std.traits : FieldNameTuple;
import uim.platform.situation_automation;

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
  SituationTemplate a;
  a.id = SituationTemplateId("p1");
  a.tenantId = TenantId("t");
  a.name = "Late delivery";
  a.category = SituationCategory.procurement;
  a.labels = ["prod", "eu"];
  a.status = TemplateStatus.active;
  a.createdAt = 42L.toSysTime;
  auto doc = entityToRecord(a);
  assert(doc["category"].get!string == "procurement" && doc["status"].get!string == "active" && doc["labels"].length == 2,
    doc.toString);
  auto back = recordToEntity!(SituationTemplate, SituationTemplateId)(doc);
  assert(back.id == a.id && back.tenantId == a.tenantId && back.createdAt.toStdTime == 42);
  assert(back.category == SituationCategory.procurement && back.isActive && back.labels == ["prod", "eu"]);
  AutomationRule r;
  r.priority = 5;
  r.autoResolve = true;
  r.lastExecutedAt = 7;
  auto rd = entityToRecord(r);
  assert(rd["priority"].get!long == 5 && recordToEntity!(AutomationRule, AutomationRuleId)(rd).lastExecutedAt == 7);
  // tolerant reading: unknown enum values and missing members keep the defaults; doubles read as integers
  auto bad = Json(["id": Json("x"), "status": Json("galaxy"), "priority": Json(3.0)]);
  auto read = recordToEntity!(AutomationRule, AutomationRuleId)(bad);
  assert(read.status == RuleStatus.active && read.priority == 3 && read.name == "");
}
