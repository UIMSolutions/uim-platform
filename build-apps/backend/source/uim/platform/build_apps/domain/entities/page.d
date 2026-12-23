/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A page of an application: its route, layout and component tree. A node of the
/// tree names its UI component: {"component": "<id>", "props": {…}, "children": […]}.
module uim.platform.build_apps.domain.entities.page;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct Page {
  mixin TenantEntity!PageId;

  ApplicationId applicationId;
  string name;
  string description;
  PageType pageType = PageType.blank;
  string route;
  string layoutConfig; /// JSON object
  string componentTree; /// JSON array (or one root node)
  string styleOverrides; /// JSON object
  string pageVariables; /// JSON object
  int sortOrder;
  bool isStartPage;

  /// The ids of the UI components used by the page.
  string[] componentIds() const {
    return textsNamed(jsonOrUndefined(componentTree), "component");
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireRoute(route);
    requireRange(sortOrder, 0, 100_000, "sortOrder");
    requireJson(layoutConfig, JsonKind.object, "layoutConfig");
    requireJson(componentTree, JsonKind.any, "componentTree");
    requireJson(styleOverrides, JsonKind.object, "styleOverrides");
    requireJson(pageVariables, JsonKind.object, "pageVariables");
  }
}

///
unittest {
  Page p;
  p.name = "Orders";
  p.route = "/orders";
  p.componentTree = `[{"component":"list","children":[{"component":"card"}]}]`;
  p.validate();
  assert(p.componentIds.length == 2);
  p.route = "orders";
  assert(failsWith(BuildAppsErrorKind.invalid, () { p.validate(); }));
}
