/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Business enumerations. String valued: the value is the API and storage
/// representation.
module uim.platform.ui_flexibility.domain.enumerations.flexibility;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

enum FlexApplicationStatus : string {
  active = "active", /// adaptations and personalization are served
  inactive = "inactive" /// switched off: the flex data is empty, no new content
}

/// SAPUI5 flexibility layers, lowest first. Changes of a higher layer are
/// applied after (on top of) the lower ones.
///   VENDOR         delivered by the application developer
///   PARTNER        delivered by a partner
///   CUSTOMER_BASE  delivered by the customer's developers
///   CUSTOMER       key user adaptation (versioned: draft → active)
///   USER           personalization of one end user
enum FlexLayer : string {
  vendor = "VENDOR",
  partner = "PARTNER",
  customerBase = "CUSTOMER_BASE",
  customer = "CUSTOMER",
  user = "USER"
}

/// Kind of control a variant belongs to.
enum FlexVariantType : string {
  filterBar = "filterBar",
  table = "table",
  chart = "chart",
  page = "page",
  dialog = "dialog"
}

/// Who sees a variant: only the author or everybody.
enum FlexVisibility : string {
  private_ = "private",
  public_ = "public"
}

/// Life cycle of a version of the CUSTOMER layer:
///   draft (one per application, being edited) → active (served to all
///   users, one per application) → inactive (superseded, can be reactivated)
enum FlexVersionStatus : string {
  draft = "draft",
  active = "active",
  inactive = "inactive"
}

/// Scope of a personalization setting.
enum FlexPersonalizationScope : string {
  control = "control",
  page = "page",
  app = "app"
}

enum LogSeverity : string {
  info = "info",
  warning = "warning",
  error = "error"
}

/// Area of an audit log entry (derived from the event type).
enum LogCategory : string {
  security = "security", /// login, password, token
  administration = "administration", /// users, roles, log purge
  application = "application", /// application registry
  adaptation = "adaptation", /// changes, variants, versions (key users, developers)
  personalization = "personalization", /// end-user personalization
  system = "system" /// start, demo content, housekeeping
}
