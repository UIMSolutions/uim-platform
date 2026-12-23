/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A UI component of the tenant's palette, shared by all applications.
module uim.platform.build_apps.domain.entities.ui_component;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct UIComponent {
  mixin TenantEntity!UIComponentId;

  string name;
  string description;
  ComponentCategory category = ComponentCategory.basic;
  ComponentStatus status = ComponentStatus.active;
  string version_ = "1.0.0";
  string properties; /// JSON object
  string styleProperties; /// JSON object
  string eventBindings; /// JSON object
  string dataBindings; /// JSON object
  string childComponents; /// JSON array
  string iconUrl;
  string previewUrl;

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireVersion(version_);
    requireUrl(iconUrl, "iconUrl", true);
    requireUrl(previewUrl, "previewUrl", true);
    requireJson(properties, JsonKind.object, "properties");
    requireJson(styleProperties, JsonKind.object, "styleProperties");
    requireJson(eventBindings, JsonKind.object, "eventBindings");
    requireJson(dataBindings, JsonKind.object, "dataBindings");
    requireJson(childComponents, JsonKind.array, "childComponents");
  }
}
