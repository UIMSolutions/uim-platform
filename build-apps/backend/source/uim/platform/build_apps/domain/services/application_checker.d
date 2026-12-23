/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The application check: every rule a definition must meet before it can be
/// built. Errors fail the build, warnings do not. Pure — it works on a snapshot.
module uim.platform.build_apps.domain.services.application_checker;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// Everything an application consists of.
struct ApplicationSnapshot {
  Application application;
  Page[] pages; /// in display order
  DataEntity[] entities;
  DataConnection[] connections;
  LogicFlow[] flows;
  UIComponent[] components; /// the palette of the tenant
}

Finding[] checkApplication(ApplicationSnapshot s) {
  Finding[] findings;
  void report(FindingSeverity severity, string code, string objectType, string objectId, string[] args...) {
    findings ~= Finding(severity, code, objectType, objectId, args.dup);
  }

  with (FindingSeverity) {
    auto app = s.application;
    if (s.pages.length == 0)
      report(error, "noPages", "application", app.id.value, app.name);
    else if (!s.pages.any!(p => p.isStartPage))
      report(error, "noStartPage", "application", app.id.value, app.name);
    if (app.appType != AppType.web && app.iconUrl.length == 0)
      report(warning, "noIcon", "application", app.id.value, app.name);

    foreach (p; s.pages) {
      auto used = p.componentIds;
      if (used.length == 0)
        report(warning, "emptyPage", "page", p.id.value, p.name);
      foreach (id; used) {
        auto found = s.components.find!(c => c.id.value == id);
        if (found.empty)
          report(error, "unknownComponent", "page", p.id.value, p.name, id);
        else if (found.front.status == ComponentStatus.deprecated_)
          report(warning, "deprecatedComponent", "page", p.id.value, p.name, found.front.name);
      }
    }
    foreach (e; s.entities) {
      if (e.fieldNames.length == 0)
        report(error, "entityWithoutFields", "entity", e.id.value, e.name);
      else if (e.primaryKey.length == 0)
        report(warning, "entityWithoutKey", "entity", e.id.value, e.name);
    }
    foreach (c; s.connections) {
      if (!c.isComplete)
        report(error, "connectionIncomplete", "connection", c.id.value, c.name);
      else if (c.status == ConnectionStatus.error || c.status == ConnectionStatus.disconnected)
        report(warning, "connectionDown", "connection", c.id.value, c.name);
    }
    foreach (f; s.flows) {
      if (f.status != FlowStatus.active)
        continue; // not part of the application
      auto nodes = jsonOrUndefined(f.nodes);
      if (jsonCount(f.nodes) == 0) {
        report(warning, "emptyFlow", "flow", f.id.value, f.name);
        continue;
      }
      void references(string member, scope bool delegate(string) @safe exists) {
        foreach (id; textsNamed(nodes, member))
          if (!exists(id))
            report(error, "unknownReference", "flow", f.id.value, f.name, "@term." ~ member, id);
      }

      references("connection", (string id) => s.connections.any!(c => c.id.value == id));
      references("entity", (string id) => s.entities.any!(e => e.id.value == id));
      references("page", (string id) => s.pages.any!(p => p.id.value == id));
    }
  }
  // errors first
  return findings.filter!(f => f.severity == FindingSeverity.error).array
    ~ findings.filter!(f => f.severity == FindingSeverity.warning).array;
}

///
unittest {
  ApplicationSnapshot s;
  s.application.id = ApplicationId("a");
  s.application.name = "Shop";
  assert(checkApplication(s).map!(f => f.code).array == ["noPages"]);
  UIComponent card;
  card.id = UIComponentId("card");
  card.name = "Card";
  s.components = [card];
  Page p;
  p.id = PageId("home");
  p.name = "Home";
  p.isStartPage = true;
  p.componentTree = `[{"component":"card"}]`;
  s.pages = [p];
  assert(checkApplication(s).length == 0);
  s.components[0].status = ComponentStatus.deprecated_;
  s.pages[0].componentTree = `[{"component":"card"},{"component":"map"}]`;
  assert(checkApplication(s).map!(f => f.code).array == ["unknownComponent", "deprecatedComponent"], "errors first");
  LogicFlow f;
  f.id = LogicFlowId("f");
  f.nodes = `[{"type":"httpRequest","connection":"erp"}]`;
  s.flows = [f];
  assert(checkApplication(s).any!(x => x.code == "unknownReference"));
  s.flows[0].status = FlowStatus.inactive;
  assert(!checkApplication(s).any!(x => x.code == "unknownReference"), "inactive flows are left out");
}
