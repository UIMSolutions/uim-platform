/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A saved view of a variant management control (filter bar, table, chart):
/// a named content (filter values, columns, sorting) for one
/// persistencyKey. Key users create public CUSTOMER layer variants (in the
/// draft); end users create USER layer variants, private or public.
module uim.platform.ui_flexibility.domain.entities.variant;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct FlexVariant {
  mixin TenantEntity!FlexVariantId;

  FlexApplicationId applicationId;
  string persistencyKey; /// id of the variant management control
  FlexVariantType variantType = FlexVariantType.filterBar;
  string name;
  string content = "{}"; /// JSON object: filter values, columns, sorting
  FlexLayer layer = FlexLayer.user;
  FlexVisibility visibility = FlexVisibility.private_;
  bool isDefault; /// the variant selected initially (per persistencyKey, layer and user)
  bool executeOnSelect; /// run the query (filter bar "Go") when selected
  FlexVersionId versionId; /// CUSTOMER layer: the version (draft) holding the variant
  string userId; /// USER layer: the owner

  bool isVersioned() const {
    return layer == FlexLayer.customer;
  }

  /// Visible to the user: public, the own ones, or a lower layer (delivered).
  bool isVisibleTo(string user) const {
    return layer != FlexLayer.user || visibility == FlexVisibility.public_ || userId == user;
  }

  void validate(size_t maxContentBytes = defaultMaxContentBytes) const {
    requireId(id.value, "id");
    requireId(applicationId.value, "applicationId");
    if (!isValidSelector(persistencyKey))
      throw FlxException.invalid("error.invalidSelector", "@field.persistencyKey", persistencyKey);
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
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
  FlexVariant v;
  v.id = FlexVariantId("v1");
  v.applicationId = FlexApplicationId("sales");
  v.persistencyKey = "app--filterBar";
  v.name = "Open orders";
  v.userId = "ada";
  v.validate();
  assert(v.isVisibleTo("ada") && !v.isVisibleTo("bob"));
  v.visibility = FlexVisibility.public_;
  assert(v.isVisibleTo("bob"));
  v.layer = FlexLayer.customer;
  assert(failsWith(FlxErrorKind.invalid, () { v.validate(); }), "customer layer needs a version");
}
