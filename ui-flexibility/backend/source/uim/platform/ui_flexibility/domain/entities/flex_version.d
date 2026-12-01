/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A version of the key user adaptation (CUSTOMER layer) of an application.
/// Versions are snapshots: a new draft starts as a copy of the active
/// version, key users edit the draft, activating it makes it the version all
/// users get (the previous one becomes inactive and can be reactivated).
module uim.platform.ui_flexibility.domain.entities.flex_version;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct FlexVersion {
  mixin TenantEntity!FlexVersionId;

  FlexApplicationId applicationId;
  long versionNumber; /// 1, 2, … in order of first activation; 0 while draft
  string title;
  string description;
  FlexVersionStatus status = FlexVersionStatus.draft;
  FlexVersionId basedOnVersionId; /// the version the draft was copied from
  long activatedAt; /// std time of the last activation
  string activatedBy;

  bool isDraft() const {
    return status == FlexVersionStatus.draft;
  }

  bool isActive() const {
    return status == FlexVersionStatus.active;
  }

  void validate() const {
    requireId(id.value, "id");
    requireId(applicationId.value, "applicationId");
    requireMaxLength(title, 200, "title");
    requireMaxLength(description, 2000, "description");
    if (isDraft && versionNumber != 0)
      throw FlxException.invalid("error.draftNumber");
    if (!isDraft && versionNumber <= 0)
      throw FlxException.invalid("error.versionNumber");
  }
}

/// "Version 3" / "Draft" when no title is set.
string versionLabel(const FlexVersion v) {
  if (v.title.length)
    return v.title;
  return v.isDraft ? "Draft" : "Version " ~ v.versionNumber.to!string;
}

///
unittest {
  FlexVersion v;
  v.id = FlexVersionId("v");
  v.applicationId = FlexApplicationId("sales");
  v.validate();
  assert(v.isDraft && versionLabel(v) == "Draft");
  v.status = FlexVersionStatus.active;
  assert(failsWith(FlxErrorKind.invalid, () { v.validate(); }));
  v.versionNumber = 2;
  v.validate();
  assert(versionLabel(v) == "Version 2");
}
