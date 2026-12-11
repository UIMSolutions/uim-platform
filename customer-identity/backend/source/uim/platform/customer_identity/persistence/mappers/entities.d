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
///   double                        as is
///   name_ (D keywords)            "name"
///
/// Reading is tolerant: missing or unknown values keep their defaults.
module uim.platform.customer_identity.persistence.mappers.entities;

import std.traits : FieldNameTuple;
import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

private enum string[] auditAttributes = ["tenantId", "id", "createdBy", "createdAt", "updatedBy", "updatedAt"];

/// Record key of an attribute ("scope_" → "scope").
string recordKey(string attribute) pure {
  return attribute.length > 1 && attribute[$ - 1] == '_' ? attribute[0 .. $ - 1] : attribute;
}

private enum bool persisted(string name) = !auditAttributes.canFind(name);

private enum bool isTypedId(M) = is(M == struct) && __traits(hasMember, M, "value");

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
        else static if (isTypedId!M)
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
          __traits(getMember, e, name) = textsField(d, key);
        else static if (isTypedId!M)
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
  Schedule a;
  a.id = ScheduleId("nightly");
  a.tenantId = TenantId("t");
  a.kind = ScheduleKind.once;
  a.runs = 6;
  a.input = ["app=shop", "region=eu10"];
  a.createdAt = 42L.toSysTime;
  auto doc = entityToRecord(a);
  assert(doc["kind"].get!string == "once" && doc["runs"].get!long == 6, doc.toString);
  auto back = recordToEntity!(Schedule, ScheduleId)(doc);
  assert(back.id == a.id && back.tenantId == a.tenantId && back.createdAt.toStdTime == 42 && back.input == a.input);
  assert(back.kind == ScheduleKind.once && back.isActive);
  Command c;
  c.version_ = "2.1.0";
  c.deprecated_ = true;
  auto cd = entityToRecord(c);
  assert(cd["version"].get!string == "2.1.0" && "version_" !in cd && cd["deprecated"].get!bool,
    "D keywords: version_ is stored as version");
  auto cr = recordToEntity!(Command, CommandId)(cd);
  assert(cr.version_ == "2.1.0" && cr.deprecated_);
  // tolerant reading: unknown enum values and missing members keep the defaults; doubles read as integers
  auto bad = Json(["id": Json("x"), "status": Json("exploded"), "currentStep": Json(3.0)]);
  auto read = recordToEntity!(Execution, ExecutionId)(bad);
  assert(read.status == ExecutionStatus.running && read.currentStep == 3 && read.trigger == ExecutionTrigger.manual);
}
