/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A record of a data product as ingested: its source attributes as a JSON
/// object. Composition runs map, match and merge the records into
/// customer profiles.
module uim.platform.datasphere_composer.domain.entities.source_record;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum size_t maxRecordBytes = 64 * 1024;

struct SourceRecord {
  mixin TenantEntity!SourceRecordId;

  DataProductId dataProductId;
  string externalId; /// key in the source system
  string attributes; /// JSON object: source attribute → value

  /// The source attributes as texts (numbers and booleans as text; nested values as JSON).
  string[string] values() const @trusted {
    string[string] result;
    auto j = jsonOrUndefined(attributes);
    if (!j.isObject)
      return result;
    foreach (string key, value; j) {
      switch (value.type) {
      case Json.Type.string:
        result[key] = value.get!string;
        break;
      case Json.Type.null_:
      case Json.Type.undefined:
        break;
      case Json.Type.int_:
      case Json.Type.float_:
      case Json.Type.bool_:
      case Json.Type.bigInt:
        result[key] = value.toString;
        break;
      default:
        result[key] = value.toString;
      }
    }
    return result;
  }

  void validate() const {
    requireText(dataProductId.value, "dataProductId");
    requireMaxLength(externalId, 200, "externalId");
    if (attributes.length > maxRecordBytes)
      throw ComposerException.invalid("error.tooLarge", "@field.attributes", maxRecordBytes.to!string);
    if (attributes.strip.length == 0)
      throw ComposerException.invalid("error.required", "@field.attributes");
    requireJson(attributes, JsonKind.object, "attributes");
  }
}

///
unittest {
  SourceRecord r;
  r.dataProductId = DataProductId("bp");
  r.attributes = `{"Mail":"ada@example.com","Age":36,"Vip":true,"Note":null}`;
  r.validate();
  auto v = r.values;
  assert(v["Mail"] == "ada@example.com" && v["Age"] == "36" && v["Vip"] == "true" && "Note" !in v);
  r.attributes = `[1]`;
  assert(failsWith(ComposerErrorKind.invalid, () { r.validate(); }));
}
