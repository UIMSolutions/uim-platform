/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maps a source attribute of a data product onto a profile attribute,
/// optionally transformed. Several sources of one target are joined in the
/// order of sortOrder with the delimiter (e.g. street and house number).
module uim.platform.datasphere_composer.domain.entities.attribute_mapping;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct AttributeMapping {
  mixin TenantEntity!AttributeMappingId;

  DataSourceConfigId configId;
  string sourceAttributeName;
  AttributeDataType sourceDataType = AttributeDataType.string_;
  string targetAttributeName; /// a profile attribute
  AttributeDataType targetDataType = AttributeDataType.string_;
  TransformationType transformation = TransformationType.none;
  string transformationParameter; /// prefix / suffix text
  string delimiter = " "; /// joins several sources of one target
  int sortOrder;
  bool active = true;

  /// "Mail → email" (audit, search, messages).
  string name() const {
    return sourceAttributeName ~ " → " ~ targetAttributeName;
  }

  void validate() const {
    requireText(configId.value, "configId");
    requireName(sourceAttributeName, "sourceAttributeName");
    requireText(targetAttributeName, "targetAttributeName");
    if (!isProfileAttribute(targetAttributeName))
      throw ComposerException.invalid("error.invalidValue", "@field.targetAttributeName", targetAttributeName,
        profileAttributes.join(", "));
    requireMaxLength(transformationParameter, 200, "transformationParameter");
    requireMaxLength(delimiter, 10, "delimiter");
    requireRange(sortOrder, 0, 9999, "sortOrder");
    if ((transformation == TransformationType.prefix || transformation == TransformationType.suffix)
      && transformationParameter.length == 0)
      throw ComposerException.invalid("error.required", "@field.transformationParameter");
  }
}

/// Apply a transformation to a value.
string transformValue(string value, TransformationType t, string parameter) {
  final switch (t) {
  case TransformationType.none:
  case TransformationType.toString_:
    return value;
  case TransformationType.trim:
    return value.strip;
  case TransformationType.upper:
    return value.toUpper;
  case TransformationType.lower:
    return value.toLower;
  case TransformationType.toNumber:
    auto v = value.strip;
    try
      return v.to!double.to!string;
    catch (Exception)
      return "";
  case TransformationType.toDate:
    auto v = value.strip;
    return v.length >= 10 && v[4] == '-' && v[7] == '-' ? v[0 .. 10] : v;
  case TransformationType.digits:
    return value.filter!(c => c >= '0' && c <= '9').to!string;
  case TransformationType.prefix:
    return value.length ? parameter ~ value : value;
  case TransformationType.suffix:
    return value.length ? value ~ parameter : value;
  }
}

///
unittest {
  AttributeMapping m;
  m.configId = DataSourceConfigId("c");
  m.sourceAttributeName = "Mail";
  m.targetAttributeName = "email";
  m.validate();
  assert(m.name == "Mail → email");
  m.targetAttributeName = "salary";
  assert(failsWith(ComposerErrorKind.invalid, () { m.validate(); }));
  assert(transformValue(" A ", TransformationType.trim, "") == "A" && transformValue("+49 (30) 1", TransformationType.digits, "") == "49301");
  assert(transformValue("2026-12-23T10:00:00Z", TransformationType.toDate, "") == "2026-12-23");
  assert(transformValue("x", TransformationType.prefix, "DE-") == "DE-x" && transformValue("", TransformationType.prefix, "DE-") == "");
  assert(transformValue("12", TransformationType.toNumber, "") == "12" && transformValue("n/a", TransformationType.toNumber, "") == "");
}
