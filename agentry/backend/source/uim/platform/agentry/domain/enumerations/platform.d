/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Enumerations of tenancy, notifications and the Agentry client runtime.
/// Conversion from / to text: enumValue, parseEnum, tryParseEnum.
module uim.platform.agentry.domain.enumerations.platform;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Subscription plan of a tenant (default quotas: see TenantQuota).
enum TenantPlan {
  free,
  standard,
  enterprise
}

enum TenantStatus {
  active,
  suspended
}

enum NotificationPriority {
  low,
  medium,
  high
}

/// Kinds of elements of an Agentry application project.
enum MetadataType : string {
  module_ = "module",
  object = "object",
  transaction = "transaction",
  fetch = "fetch",
  action = "action",
  screenSet = "screenSet",
  rule = "rule",
  report = "report",
  step = "step",
  dataTable = "dataTable",
  complexTable = "complexTable",
  style = "style",
  globalSetting = "globalSetting"
}

/// Data tables are simple key/value lists; complex tables are indexed,
/// searchable multi column tables kept on the client.
enum DataTableKind {
  data,
  complex
}

/// Network a transmit configuration applies to.
enum ConnectType {
  any,
  wifi,
  cellular,
  ethernet,
  vpn
}

/// What a client transaction does with its object.
enum TransactionOperation : string {
  add = "add",
  edit = "edit",
  delete_ = "delete"
}

/// Processing state of a transaction captured offline on a client.
enum TransactionStatus {
  queued,
  applied,
  failed,
  discarded
}

enum PushStatus {
  draft,
  sent,
  failed
}

///
unittest {
  assert(enumValue(MetadataType.module_) == "module");
  assert(parseEnum!MetadataType("screenset", MetadataType.rule) == MetadataType.screenSet);
  assert(enumValues!TenantPlan == ["free", "standard", "enterprise"]);
}
