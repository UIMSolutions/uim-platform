/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A data product of a provider (e.g. the business partners of an
/// S/4HANA system) with the schema of its records. Enabled, active data
/// products of active providers with a source configuration feed the
/// composition. Deleting one deletes its source configuration, mappings
/// and records.
module uim.platform.datasphere_composer.domain.entities.data_product;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// One attribute of the schema of a data product (value object).
struct AttributeSchema {
  string name;
  AttributeDataType dataType = AttributeDataType.string_;
  bool required;
  string description;
}

struct DataProduct {
  mixin TenantEntity!DataProductId;

  DataProviderId providerId;
  string name;
  string description;
  ProductStatus status = ProductStatus.active;
  string namespace; /// business domain, e.g. sap.s4.businesspartner
  string schemaVersion = "1.0.0";
  string schema; /// JSON array of {name, dataType, required, description}
  bool enabled = true;

  bool feedsComposition() const {
    return enabled && status == ProductStatus.active;
  }

  /// The attributes of the schema (validated when saved).
  AttributeSchema[] attributes() const @trusted {
    AttributeSchema[] result;
    auto j = jsonOrUndefined(schema);
    if (j.type != Json.Type.array)
      return null;
    foreach (item; j.get!(Json[]))
      if (item.isObject)
        result ~= AttributeSchema(textField(item, "name"), domainEnumOr!AttributeDataType(textField(item, "dataType"),
            AttributeDataType.string_), boolField(item, "required", false), textField(item, "description"));
    return result;
  }

  string[] attributeNames() const {
    return attributes.map!(a => a.name).array;
  }

  void validate() const @trusted {
    requireName(name);
    requireText(providerId.value, "providerId");
    requireMaxLength(description, maxDescriptionLength, "description");
    requireMaxLength(namespace, 200, "namespace");
    requireVersion(schemaVersion);
    auto j = requireJson(schema, JsonKind.array, "schema");
    if (j.type != Json.Type.array)
      return;
    string[] seen;
    foreach (item; j.get!(Json[])) {
      if (!item.isObject || textField(item, "name").strip.length == 0)
        throw ComposerException.invalid("error.attributeName");
      auto n = textField(item, "name").strip;
      if (seen.canFind(n))
        throw ComposerException.invalid("error.attributeTwice", n);
      seen ~= n;
      parseDomainEnumOr!AttributeDataType(textField(item, "dataType"), AttributeDataType.string_, "dataType");
    }
  }
}

///
unittest {
  DataProduct p;
  p.name = "Business Partners";
  p.providerId = DataProviderId("s4");
  p.schema = `[{"name":"BusinessPartner","dataType":"string","required":true},{"name":"EmailAddress"}]`;
  p.validate();
  assert(p.attributeNames == ["BusinessPartner", "EmailAddress"] && p.attributes[0].required && p.feedsComposition);
  p.schema = `[{"name":"a"},{"name":"a"}]`;
  assert(failsWith(ComposerErrorKind.invalid, () { p.validate(); }));
  p.schema = `[{"name":"a","dataType":"blob"}]`;
  assert(failsWith(ComposerErrorKind.invalid, () { p.validate(); }));
}
