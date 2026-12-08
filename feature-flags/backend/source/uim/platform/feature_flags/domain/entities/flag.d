/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A feature flag: a named switch of a service instance with typed
/// variations. Enabled flags serve the variation of the first matching
/// targeting rule, else the default variation; disabled and archived flags
/// serve the off variation. Boolean flags have the variations "true" and
/// "false"; string, number and json flags 2-20 distinct values.
///
/// A temporary flag has an expiry date: after it the flag is reported (it
/// keeps working) so that it gets removed from the code. The evaluation
/// counters are summarized by the housekeeping.
module uim.platform.feature_flags.domain.entities.flag;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// Most variations of a flag.
enum size_t maxVariations = 20;
/// Longest variation value (json payloads).
enum size_t maxVariationLength = 4000;

struct FeatureFlag {
  mixin TenantEntity!FlagId;

  InstanceId instanceId;
  string name; /// unique per instance: the key of the applications
  string description;
  FlagType type_ = FlagType.boolean;
  FlagState state = FlagState.disabled;
  string[] variations;
  string defaultVariation; /// enabled, no rule matches
  string offVariation; /// disabled or archived
  long expiresAt; /// std time; 0 = permanent flag
  string owner; /// responsible person or team
  string[] labels;
  long evaluationCount;
  long lastEvaluatedAt;

  bool isEnabled() const {
    return state == FlagState.enabled;
  }

  bool isArchived() const {
    return state == FlagState.archived;
  }

  bool isTemporary() const {
    return expiresAt > 0;
  }

  bool isExpiredAt(long now) const {
    return expiresAt > 0 && expiresAt <= now && !isArchived;
  }

  bool hasVariation(string value) const {
    return variations.canFind(value);
  }

  void validate() const {
    requireId(id.value, "flagId");
    requireId(instanceId.value, "instanceId");
    requireFlagName(name);
    requireMaxLength(description, 1000, "description");
    requireMaxLength(owner, 256, "owner");
    requireVariations(type_, variations);
    if (!hasVariation(defaultVariation))
      throw FflException.invalid("error.unknownVariation", "@field.defaultVariation", defaultVariation);
    if (!hasVariation(offVariation))
      throw FflException.invalid("error.unknownVariation", "@field.offVariation", offVariation);
    requireLabels(labels);
  }
}

/// The variations of a new flag of the type, if none are given.
string[] defaultVariations(FlagType type) {
  final switch (type) {
  case FlagType.boolean:
    return ["true", "false"];
  case FlagType.string_:
    return ["on", "off"];
  case FlagType.number:
    return ["1", "0"];
  case FlagType.json:
    return [`{"enabled":true}`, `{"enabled":false}`];
  }
}

/// The canonical text of a value of the type ("TRUE" → "true", " 1.50 " →
/// "1.5", JSON without blanks); throws invalid for values of another type.
string canonicalVariation(FlagType type, string value) @trusted {
  auto v = value.strip;
  final switch (type) {
  case FlagType.boolean:
    auto b = v.toLower;
    if (b != "true" && b != "false")
      throw FflException.invalid("error.variationType", value, "boolean");
    return b;
  case FlagType.string_:
    return value;
  case FlagType.number:
    import std.conv : ConvException;
    import std.format : format;

    try {
      auto d = v.to!double;
      if (d != d || d == double.infinity || d == -double.infinity)
        throw new ConvException("not finite");
      return d == cast(long) d && v.length < 16 ? (cast(long) d).to!string : format("%.15g", d);
    } catch (ConvException) {
      throw FflException.invalid("error.variationType", value, "number");
    }
  case FlagType.json:
    try
      return parseJsonString(v).toString;
    catch (Exception) {
      throw FflException.invalid("error.variationType", value, "json");
    }
  }
}

/// Boolean flags have exactly "true" and "false"; the others 2-20 distinct
/// values of their type (strings: 1-4000 characters).
void requireVariations(FlagType type, const string[] variations) {
  if (type == FlagType.boolean) {
    if (variations.length != 2 || !variations.canFind("true") || !variations.canFind("false"))
      throw FflException.invalid("error.booleanVariations");
    return;
  }
  if (variations.length < 2 || variations.length > maxVariations)
    throw FflException.invalid("error.variationCount", maxVariations.to!string);
  foreach (i, v; variations) {
    if (v.length == 0)
      throw FflException.invalid("error.required", "@field.variations");
    requireMaxLength(v, maxVariationLength, "variations");
    if (canonicalVariation(type, v) != v)
      throw FflException.invalid("error.variationType", v, cast(string) type);
    if (variations[0 .. i].canFind(v))
      throw FflException.invalid("error.duplicateVariation", v);
  }
}

///
unittest {
  FeatureFlag f;
  f.id = FlagId("f1");
  f.instanceId = InstanceId("shop");
  f.name = "new-checkout";
  f.variations = defaultVariations(FlagType.boolean);
  f.defaultVariation = "true";
  f.offVariation = "false";
  f.validate();
  f.offVariation = "maybe";
  assert(failsWith(FflErrorKind.invalid, () { f.validate(); }), "off variation must exist");
  f.offVariation = "false";
  f.variations = ["true", "false", "x"];
  assert(failsWith(FflErrorKind.invalid, () { f.validate(); }), "boolean: true and false only");
  f.type_ = FlagType.string_;
  f.variations = ["blue", "green", "blue"];
  assert(failsWith(FflErrorKind.invalid, () { requireVariations(f.type_, f.variations); }), "duplicates");
  requireVariations(FlagType.number, ["1", "2.5"]);
  assert(failsWith(FflErrorKind.invalid, () { requireVariations(FlagType.number, ["1", "x"]); }));
  assert(canonicalVariation(FlagType.boolean, " TRUE ") == "true");
  assert(canonicalVariation(FlagType.number, " 1.50 ") == "1.5" && canonicalVariation(FlagType.number, "10") == "10");
  assert(canonicalVariation(FlagType.json, `{ "a" : 1 }`) == `{"a":1}`);
  assert(failsWith(FflErrorKind.invalid, () { canonicalVariation(FlagType.json, "{"); }));
  f.expiresAt = 10;
  assert(f.isTemporary && f.isExpiredAt(10) && !f.isExpiredAt(9));
  f.state = FlagState.archived;
  assert(!f.isExpiredAt(20), "archived flags are done");
}
