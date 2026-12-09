/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A stored set of input values for a command ("key=value" lines), like the
/// inputs of SAP Automation Pilot. Values of sensitive keys (and of secret
/// parameters) are masked in every response; sending the mask back on an
/// update keeps the stored value.
module uim.platform.automation_pilot.domain.entities.input_set;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct InputSet {
  mixin TenantEntity!InputSetId;

  string name;
  string description;
  string commandId;
  string[] values; /// "key=value"
  string[] sensitiveKeys;

  string[string] valueMap() const {
    return parseKeyValues(values);
  }

  /// The values with sensitive ones masked.
  string[] maskedValues() const {
    return keyValueLines(maskSecrets(valueMap, sensitiveKeys));
  }

  /// Take new values; masked ones keep the stored value.
  void assignValues(const string[] lines) {
    auto old = valueMap;
    auto next = parseKeyValues(lines);
    foreach (k, v; next)
      if (v == maskedValue) {
        if (auto o = k in old)
          next[k] = *o;
        else
          throw AplException.invalid("error.maskedUnknown", k);
      }
    values = keyValueLines(next);
  }

  void validate() const {
    requireId(id.value, "inputSetId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 2000, "description");
    requireId(commandId, "commandId");
    if (values.length > maxParameters)
      throw AplException.invalid("error.tooManyValues", "@field.values", maxParameters.to!string);
    valueMap();
    foreach (k; sensitiveKeys)
      requireId(k, "parameterKey");
  }
}

///
unittest {
  InputSet s;
  s.id = InputSetId("shop-prod");
  s.name = "Shop production";
  s.commandId = "restart-app";
  s.values = ["app=shop", "password=geheim"];
  s.sensitiveKeys = ["password"];
  s.validate();
  assert(s.maskedValues == ["app=shop", "password=" ~ maskedValue]);
  s.assignValues(["app=shop2", "password=" ~ maskedValue]);
  assert(s.valueMap == ["app": "shop2", "password": "geheim"]);
  assert(failsWith(AplErrorKind.invalid, () { s.assignValues(["token=" ~ maskedValue]); }));
}
