/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A UI change (SAPUI5 flexibility change file): what to do (changeType,
/// content) with which control (selector) in which layer. CUSTOMER layer
/// changes belong to a version (the draft while they are edited); USER
/// layer changes belong to one user; the lower layers are delivered content.
module uim.platform.ui_flexibility.domain.entities.change;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// Change types of the SAPUI5 key user adaptation (others are accepted too).
enum string[] knownChangeTypes = [
    "rename", "hideControl", "unhideControl", "moveControls", "moveElements", "addFields", "addGroup",
    "removeGroup", "renameGroup", "addSection", "stashControl", "unstashControl", "addXML", "addIFrame",
    "propertyChange", "propertyBindingChange", "combineButtons", "splitMenuButton", "addColumn", "removeColumn"
  ];

struct FlexChange {
  mixin TenantEntity!FlexChangeId;

  FlexApplicationId applicationId;
  FlexLayer layer = FlexLayer.customer;
  string changeType; /// "rename", "hideControl", "moveControls", …
  string selector; /// id of the changed control ("app--page--title")
  string controlType; /// "sap.m.Title"
  string content = "{}"; /// JSON object: the change specific payload
  string[] dependentSelectors; /// controls the change also depends on
  FlexVersionId versionId; /// CUSTOMER layer: the version (draft) holding the change
  string userId; /// USER layer: the owner

  bool isVersioned() const {
    return layer == FlexLayer.customer;
  }

  void validate(size_t maxContentBytes = defaultMaxContentBytes) const {
    requireId(id.value, "id");
    requireId(applicationId.value, "applicationId");
    requireText(changeType, "changeType");
    if (!isValidId(changeType))
      throw FlxException.invalid("error.invalidId", "@field.changeType", changeType);
    if (!isValidSelector(selector))
      throw FlxException.invalid("error.invalidSelector", "@field.selector", selector);
    foreach (s; dependentSelectors)
      if (!isValidSelector(s))
        throw FlxException.invalid("error.invalidSelector", "@field.dependentSelectors", s);
    requireMaxLength(controlType, 200, "controlType");
    if (content.length > maxContentBytes)
      throw FlxException.invalid("error.contentTooLarge", "@field.content", maxContentBytes.to!string);
    if (isVersioned && versionId.isNull)
      throw FlxException.invalid("error.required", "@field.versionId");
    if (layer == FlexLayer.user && userId.length == 0)
      throw FlxException.invalid("error.required", "@field.userId");
  }
}

///
unittest {
  FlexChange c;
  c.id = FlexChangeId("c1");
  c.applicationId = FlexApplicationId("sales");
  c.changeType = "rename";
  c.selector = "app--page--title";
  assert(failsWith(FlxErrorKind.invalid, () { c.validate(); }), "customer layer needs a version");
  c.versionId = FlexVersionId("v0");
  c.validate();
  c.selector = "bad selector";
  assert(failsWith(FlxErrorKind.invalid, () { c.validate(); }));
  c.selector = "x";
  c.layer = FlexLayer.user;
  assert(failsWith(FlxErrorKind.invalid, () { c.validate(); }), "user layer needs a user");
  c.userId = "ada";
  c.validate();
  assert(!c.isVersioned);
}
