/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A module of a multitarget application (an app, a UI, content …) — a
/// value object of archives and solutions.
module uim.platform.solution_lifecycle.domain.types.mta_module;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct MtaModule {
  string name;
  string moduleType; /// "nodejs", "java", "html5", … (open list of the MTA specification)
  ModuleState state = ModuleState.unknown;
  string[] providedInterfaces;
  string[] requiredDependencies;
  string[] urls;

  Json toRecord() const {
    static Json texts(const string[] values) {
      auto a = Json.emptyArray;
      foreach (v; values)
        a ~= Json(v);
      return a;
    }

    auto j = Json.emptyObject;
    j["name"] = name;
    j["moduleType"] = moduleType;
    j["state"] = cast(string) state;
    j["providedInterfaces"] = texts(providedInterfaces);
    j["requiredDependencies"] = texts(requiredDependencies);
    j["urls"] = texts(urls);
    return j;
  }

  static MtaModule fromRecord(Json j) {
    MtaModule m;
    m.name = memberText(j, "name");
    m.moduleType = memberText(j, "moduleType");
    m.state = domainEnumOr!ModuleState(memberText(j, "state"), ModuleState.unknown);
    m.providedInterfaces = memberTexts(j, "providedInterfaces");
    m.requiredDependencies = memberTexts(j, "requiredDependencies");
    m.urls = memberTexts(j, "urls");
    return m;
  }
}

///
unittest {
  MtaModule m;
  m.name = "srv";
  m.state = ModuleState.started;
  m.urls = ["https://srv.example.com"];
  auto back = MtaModule.fromRecord(m.toRecord());
  assert(back == m && MtaModule.fromRecord(Json.emptyObject).state == ModuleState.unknown);
}
