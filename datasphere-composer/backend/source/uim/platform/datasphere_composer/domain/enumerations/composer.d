/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the composition model: providers and their data products,
/// unification rules, source configurations, attribute mappings and runs.
module uim.platform.datasphere_composer.domain.enumerations.composer;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// State of a data provider; only active providers feed the composition.
enum ProviderStatus : string {
  active = "active",
  inactive = "inactive",
  pending = "pending" /// not connected yet
}

/// The kind of system a provider is.
enum SystemType : string {
  s4hanaCloud = "s4hanaCloud",
  s4hanaCloudPrivate = "s4hanaCloudPrivate",
  s4hanaOnPremise = "s4hanaOnPremise",
  successFactors = "successFactors",
  salesCloud = "salesCloud",
  serviceCloud = "serviceCloud",
  commerceCloud = "commerceCloud",
  marketingCloud = "marketingCloud",
  ariba = "ariba",
  datasphere = "datasphere",
  thirdParty = "thirdParty"
}

/// State of a data product; only active, enabled products feed the composition.
enum ProductStatus : string {
  active = "active",
  inactive = "inactive",
  pending = "pending",
  error = "error"
}

/// How a unification rule compares identifiers.
enum UnificationModel : string {
  deterministic = "deterministic", /// normalized values are equal
  probabilistic = "probabilistic" /// similarity of at least the match threshold
}

/// Confidence in the data of a source; decides which value survives in a profile.
enum QualityRank : string {
  critical = "critical",
  high = "high",
  medium = "medium",
  low = "low",
  minimal = "minimal"
}

/// Format of the timestamp attribute of a source (recency of a value).
enum TimestampFormat : string {
  iso = "iso", /// 2026-12-23T10:15:00Z or 2026-12-23
  unixSeconds = "unixSeconds",
  unixMillis = "unixMillis",
  microsoftJson = "microsoftJson", /// /Date(1766484900000)/
  custom = "custom" /// documented by timestampPattern; read as ISO
}

/// Transformation of a mapped value.
enum TransformationType : string {
  none = "none",
  trim = "trim",
  upper = "upper",
  lower = "lower",
  toString_ = "toString",
  toNumber = "toNumber",
  toDate = "toDate", /// the date part of a timestamp (YYYY-MM-DD)
  digits = "digits", /// only the digits (phone numbers)
  prefix = "prefix", /// put the parameter in front
  suffix = "suffix" /// append the parameter
}

/// Data type of a schema attribute.
enum AttributeDataType : string {
  string_ = "string",
  number = "number",
  integer = "integer",
  boolean_ = "boolean",
  date = "date",
  dateTime = "dateTime",
  object_ = "object",
  array_ = "array"
}

/// Outcome of a composition run.
enum RunStatus : string {
  completed = "completed",
  failed = "failed"
}

/// Severity of a finding of the composition check.
enum FindingSeverity : string {
  error = "error",
  warning = "warning"
}

/// The attributes of a customer profile (targets of attribute mappings).
enum string[] profileAttributes = [
    "externalId", "firstName", "lastName", "fullName", "email", "phone", "street", "city", "postalCode", "country",
    "countryCode", "birthDate", "company"
  ];

bool isProfileAttribute(string name) pure {
  return profileAttributes.canFind(name);
}

/// Smaller is better (critical = 0).
int rankOrder(QualityRank r) pure {
  final switch (r) {
  case QualityRank.critical:
    return 0;
  case QualityRank.high:
    return 1;
  case QualityRank.medium:
    return 2;
  case QualityRank.low:
    return 3;
  case QualityRank.minimal:
    return 4;
  }
}

///
unittest {
  assert(isProfileAttribute("email") && !isProfileAttribute("salary"));
  assert(rankOrder(QualityRank.critical) < rankOrder(QualityRank.minimal));
}
