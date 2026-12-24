/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Compile-time mapping between inputs and entities: members of the same name are
/// copied, so no attribute can be forgotten in one direction.
///
///   string  → string (trimmed) | string enum (parsed; "" = the default) | typed id
///   string[], bool, int, long  as is
module uim.platform.html_repository.application.services.mapping;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

import std.traits : FieldNameTuple;

private enum bool isTypedId(M) = is(M == struct) && __traits(hasMember, M, "value");

/// The input that describes the entity as it is; skipped members keep their default.
TInput inputOf(TInput, string[] skip = null, E)(const E e) @trusted {
  TInput i;
  static foreach (name; FieldNameTuple!TInput)
    static if (!skip.canFind(name) && __traits(hasMember, E, name)) {{
      alias M = typeof(__traits(getMember, E.init, name));
      static if (isTypedId!M)
        __traits(getMember, i, name) = __traits(getMember, e, name).value;
      else static if (is(M == string[]))
        __traits(getMember, i, name) = __traits(getMember, e, name).dup;
      else static if (is(M == enum))
        __traits(getMember, i, name) = cast(string) __traits(getMember, e, name);
      else
        __traits(getMember, i, name) = __traits(getMember, e, name);
    }}
  return i;
}

/// Copy (and parse) the input onto the entity; skipped members are left alone.
void assignInput(string[] skip = null, E, TInput)(ref E e, const TInput i) {
  static foreach (name; FieldNameTuple!TInput)
    static if (!skip.canFind(name) && __traits(hasMember, E, name)) {{
      alias M = typeof(__traits(getMember, E.init, name));
      static if (isTypedId!M)
        __traits(getMember, e, name) = M(__traits(getMember, i, name).strip);
      else static if (is(M == enum))
        __traits(getMember, e, name) = parseDomainEnumOr!M(__traits(getMember, i, name), __traits(getMember, E.init, name),
          apiName(name));
      else static if (is(M == string))
        __traits(getMember, e, name) = __traits(getMember, i, name).strip;
      else static if (is(M == string[]))
        __traits(getMember, e, name) = cleanList(__traits(getMember, i, name));
      else
        __traits(getMember, e, name) = __traits(getMember, i, name);
    }}
}

///
unittest {
  RouteInput i;
  i.appId = "orders";
  i.name = " orders ";
  i.priority = 3;
  AppRoute r;
  assignInput(r, i);
  assert(r.appId.value == "orders" && r.name == "orders" && r.priority == 3 && r.enabled);
  assert(inputOf!RouteInput(r).name == "orders");
  AppInput ai;
  ai.visibility = "PUBLIC";
  HtmlApp a;
  assignInput(a, ai);
  assert(a.visibility == AppVisibility.public_ && inputOf!AppInput(a).visibility == "public");
  ai.visibility = "secret";
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { assignInput(a, ai); }));
}
