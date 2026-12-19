/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A message mapping: transforms a source message structure into a target
/// structure (field assignments in mappingExpression, one "target = source"
/// rule per line). Flows reference active mappings.
module uim.platform.integration_suite.domain.entities.message_mapping;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct MessageMapping {
  mixin TenantEntity!MessageMappingId;

  string packageId;
  string name;
  string description;
  string version_ = "1.0.0";
  MappingStatus status = MappingStatus.draft;
  B2bStandard sourceStandard = B2bStandard.xml;
  B2bStandard targetStandard = B2bStandard.json;
  string sourceSchema; /// name of the source structure ("ORDERS05")
  string targetSchema;
  string mappingExpression; /// "target = source" per line

  /// The rules of the expression (non-empty lines that are no comments).
  string[] rules() const {
    string[] result;
    foreach (line; mappingExpression.splitter('\n')) {
      auto l = line.strip;
      if (l.length && !l.startsWith("#") && !l.startsWith("//"))
        result ~= l.idup;
    }
    return result;
  }

  void validate() const {
    requireId(id.value, "mappingId");
    requireId(packageId, "packageId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 4000, "description");
    normalizeVersion(version_);
    requireMaxLength(sourceSchema, 200, "sourceSchema");
    requireMaxLength(targetSchema, 200, "targetSchema");
    requireMaxLength(mappingExpression, 20_000, "mappingExpression");
    foreach (r; rules)
      if (!r.canFind('='))
        throw IsuException.invalid("error.invalidMappingRule", r);
  }
}

///
unittest {
  MessageMapping m;
  m.id = MessageMappingId("orders05-to-json");
  m.packageId = "order-to-cash";
  m.name = "ORDERS05 to JSON";
  m.mappingExpression = "# header\norderId = E1EDK01/BELNR\n\ncustomer = E1EDKA1/PARTN";
  m.validate();
  assert(m.rules.length == 2);
  m.mappingExpression = "orderId";
  assert(failsWith(IsuErrorKind.invalid, () { m.validate(); }));
}
