/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// How one data product feeds the composition: the quality rank of its
/// data, where its timestamp is, identifier mappings onto unification
/// rules and rules disabled for it. One configuration per data product;
/// the provider follows from the data product.
module uim.platform.datasphere_composer.domain.entities.data_source_config;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Maps a source attribute onto an identifier attribute of a rule (value object).
struct IdentifierMapping {
  string ruleId;
  string ruleAttributeName;
  string sourceAttributeName;
  TransformationType transformationType = TransformationType.none;
}

struct DataSourceConfig {
  mixin TenantEntity!DataSourceConfigId;

  string name;
  DataProductId dataProductId;
  DataProviderId providerId; /// computed: the provider of the data product
  QualityRank qualityRank = QualityRank.medium;
  TimestampFormat timestampFormat = TimestampFormat.iso;
  string timestampField; /// source attribute with the time of a record ("" = ingestion time)
  string timestampPattern; /// documents a custom format
  string identifierMappings; /// JSON array of {ruleId, ruleAttributeName, sourceAttributeName, transformationType}
  bool enabled = true;
  string[] disabledRuleIds;

  IdentifierMapping[] identifiers() const @trusted {
    IdentifierMapping[] result;
    auto j = jsonOrUndefined(identifierMappings);
    if (j.type != Json.Type.array)
      return null;
    foreach (item; j.get!(Json[]))
      if (item.isObject)
        result ~= IdentifierMapping(textField(item, "ruleId"), textField(item, "ruleAttributeName"),
          textField(item, "sourceAttributeName"), domainEnumOr!TransformationType(textField(item, "transformationType"),
            TransformationType.none));
    return result;
  }

  bool ruleDisabled(string ruleId) const {
    return disabledRuleIds.canFind(ruleId);
  }

  void validate() const @trusted {
    requireName(name);
    requireText(dataProductId.value, "dataProductId");
    requireMaxLength(timestampField, 200, "timestampField");
    requireMaxLength(timestampPattern, 100, "timestampPattern");
    if (timestampFormat == TimestampFormat.custom && timestampPattern.strip.length == 0)
      throw ComposerException.invalid("error.required", "@field.timestampPattern");
    auto j = requireJson(identifierMappings, JsonKind.array, "identifierMappings");
    if (j.type == Json.Type.array)
      foreach (item; j.get!(Json[])) {
        if (!item.isObject || textField(item, "sourceAttributeName").strip.length == 0
          || textField(item, "ruleAttributeName").strip.length == 0)
          throw ComposerException.invalid("error.identifierMapping");
        if (!isProfileAttribute(textField(item, "ruleAttributeName")))
          throw ComposerException.invalid("error.invalidValue", "@field.ruleAttributeName",
            textField(item, "ruleAttributeName"), profileAttributes.join(", "));
        parseDomainEnumOr!TransformationType(textField(item, "transformationType"), TransformationType.none,
          "transformationType");
      }
    foreach (r; disabledRuleIds)
      requireId(r, "disabledRuleIds");
  }
}

///
unittest {
  DataSourceConfig c;
  c.name = "BP";
  c.dataProductId = DataProductId("bp");
  c.identifierMappings = `[{"ruleId":"r1","ruleAttributeName":"email","sourceAttributeName":"Mail","transformationType":"lower"}]`;
  c.validate();
  assert(c.identifiers.length == 1 && c.identifiers[0].transformationType == TransformationType.lower);
  c.timestampFormat = TimestampFormat.custom;
  assert(failsWith(ComposerErrorKind.invalid, () { c.validate(); }));
  c.timestampPattern = "dd.MM.yyyy";
  c.identifierMappings = `[{"ruleAttributeName":"email"}]`;
  assert(failsWith(ComposerErrorKind.invalid, () { c.validate(); }));
}
