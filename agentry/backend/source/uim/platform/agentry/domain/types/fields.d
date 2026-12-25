/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Compile time description of entity fields, shared by the generic record
/// mapper, the serializers, the $metadata generator and the payload reader.
module uim.platform.agentry.domain.types.fields;

import std.datetime.systime : SysTime;
import std.traits : FieldNameTuple, hasUDA;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// How a field is represented outside of the domain.
enum FieldKind {
  text,
  id,
  enumeration,
  boolean,
  number,
  timestamp,
  texts
}

/// Fields every tenant entity has (mixin TenantEntity).
enum string[] baseFields = ["tenantId", "id", "createdBy", "createdAt", "updatedBy", "updatedAt"];

/// External name of a field: "scope_" → "scope".
string fieldKey(string name) pure {
  return name.length > 1 && name[$ - 1] == '_' ? name[0 .. $ - 1] : name;
}

/// long fields named "...At" or "...Until" hold a stdTime.
bool isTimeName(string name) pure {
  return (name.length > 2 && name[$ - 2 .. $] == "At") || (name.length > 5 && name[$ - 5 .. $] == "Until");
}

template kindOf(T, string name) {
  alias F = typeof(__traits(getMember, T.init, name));
  static if (is(F == enum))
    enum kindOf = FieldKind.enumeration;
  else static if (is(F == string))
    enum kindOf = FieldKind.text;
  else static if (is(F == bool))
    enum kindOf = FieldKind.boolean;
  else static if (is(F == SysTime) || (is(F == long) && isTimeName(name)))
    enum kindOf = FieldKind.timestamp;
  else static if (is(F == int) || is(F == long))
    enum kindOf = FieldKind.number;
  else static if (is(F == string[]))
    enum kindOf = FieldKind.texts;
  else static if (is(typeof(F.init.isNull)))
    enum kindOf = FieldKind.id;
  else
    static assert(false, T.stringof ~ "." ~ name ~ ": unsupported field type " ~ F.stringof);
}

/// True if the field carries the attribute (readOnly, hidden, writeOnly).
enum bool fieldIs(T, string name, alias attribute) = hasUDA!(__traits(getMember, T, name), attribute);

/// "lastSeenAt" → "Last Seen At"
string fieldLabel(string name) pure {
  string label;
  foreach (i, c; fieldKey(name)) {
    if (i == 0)
      label ~= cast(char)(c >= 'a' && c <= 'z' ? c - 32 : c);
    else {
      if (c >= 'A' && c <= 'Z')
        label ~= ' ';
      label ~= c;
    }
  }
  return label;
}

///
unittest {
  assert(fieldKey("scope_") == "scope" && fieldKey("name") == "name");
  assert(kindOf!(UserAccount, "lockedUntil") == FieldKind.timestamp && kindOf!(UserAccount, "roles") == FieldKind.texts);
  assert(kindOf!(PushMessage, "scope_") == FieldKind.enumeration && kindOf!(PushMessage, "applicationId") == FieldKind.id);
  assert(fieldIs!(UserAccount, "passwordHash", hidden) && !fieldIs!(UserAccount, "email", hidden));
  assert(fieldLabel("lastSeenAt") == "Last Seen At");
}
