/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A personalization setting of one end user for one control of an app
/// (table columns, sorting, grouping, page layout). One setting per
/// application, user, control and aspect.
module uim.platform.ui_flexibility.domain.entities.personalization;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// Aspects of the SAPUI5 personalization dialogs (others are accepted too).
enum string[] knownAspects = ["columns", "sort", "filter", "group", "layout", "aggregate"];

struct FlexPersonalization {
  mixin TenantEntity!FlexPersonalizationId;

  FlexApplicationId applicationId;
  string userId; /// the owner
  string controlId; /// the personalized control ("app--table")
  FlexPersonalizationScope scope_ = FlexPersonalizationScope.control;
  string aspect = "columns"; /// columns, sort, filter, group, layout, …
  string content = "{}"; /// JSON object: the settings

  /// The natural key (unique per tenant).
  string naturalKey() const {
    return applicationId.value ~ "|" ~ userId ~ "|" ~ controlId ~ "|" ~ aspect;
  }

  void validate(size_t maxContentBytes = defaultMaxContentBytes) const {
    requireId(id.value, "id");
    requireId(applicationId.value, "applicationId");
    requireText(userId, "userId");
    requireMaxLength(userId, 256, "userId");
    if (!isValidSelector(controlId))
      throw FlxException.invalid("error.invalidSelector", "@field.controlId", controlId);
    if (!isValidId(aspect))
      throw FlxException.invalid("error.invalidId", "@field.aspect", aspect);
    if (content.length > maxContentBytes)
      throw FlxException.invalid("error.contentTooLarge", "@field.content", maxContentBytes.to!string);
  }
}

///
unittest {
  FlexPersonalization p;
  p.id = FlexPersonalizationId("p");
  p.applicationId = FlexApplicationId("sales");
  p.controlId = "app--table";
  assert(failsWith(FlxErrorKind.invalid, () { p.validate(); }), "user required");
  p.userId = "ada";
  p.validate();
  assert(p.naturalKey == "sales|ada|app--table|columns");
}
