/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The built-in template catalog (LoadTemplateCatalog, demo content):
/// SAP Automation Pilot project templates for CAP, Fiori, SAPUI5, mobile and Java.
module uim.platform.automation_pilot.application.services.catalog;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct CatalogTemplate {
  string id;
  TemplateInput input;
}

/// The catalog (ids are stable: loading it twice adds nothing).
CatalogTemplate[] templateCatalog() {
  CatalogTemplate t(string id, string name, string description, string type, string stack, string[] stages,
    string[] services) {
    return CatalogTemplate(id, TemplateInput(name, description, type, stack, "1.0.0", stages, services, false));
  }

  return [
    t("cap-nodejs-fullstack", "Full-Stack Application (CAP Node.js)",
      "CAP service in Node.js with SAP HANA Cloud persistence, XSUAA security and an SAP Fiori elements UI",
      "cap", "cap-nodejs", ["build", "test", "deploy"], ["hana", "xsuaa", "destination", "html5-apps-repo"]),
    t("cap-java-fullstack", "Full-Stack Application (CAP Java)",
      "CAP service in Java (Spring Boot) with SAP HANA Cloud persistence and XSUAA security",
      "cap", "cap-java", ["build", "test", "deploy"], ["hana", "xsuaa"]),
    t("fiori-elements-list-report", "SAP Fiori elements List Report",
      "List report and object page on an OData V4 service", "fiori", "fiori-elements", ["build", "test", "deploy"],
      ["destination", "html5-apps-repo"]),
    t("sapui5-freestyle", "SAPUI5 Freestyle Application", "SAPUI5 application with XML views and an OData model",
      "sapui5", "sapui5", ["build", "deploy"], ["html5-apps-repo", "destination"]),
    t("mdk-mobile", "Mobile Application (MDK)",
      "Mobile development kit application for iOS and Android with offline OData", "mobile", "mobile-services",
      ["build", "test"], ["xsuaa", "destination"]),
    t("spring-boot-api", "Spring Boot REST API", "Java REST service with job scheduling and the event mesh",
      "java", "spring-boot", ["build", "test", "deploy"], ["xsuaa", "job-scheduler", "event-mesh"]),
    t("nodejs-api", "Node.js API", "Express service with an object store and connectivity to on-premise systems",
      "nodejs", "nodejs", ["build", "test", "deploy"], ["xsuaa", "objectstore", "connectivity"])
  ];
}

///
unittest {
  auto c = templateCatalog();
  assert(c.length == 7 && c[0].input.services.canFind("hana"));
  foreach (entry; c) {
    ProjectTemplate t;
    t.id = TemplateId(entry.id);
    t.name = entry.input.name;
    t.stages = entry.input.stages;
    t.services = entry.input.services;
    t.validate();
  }
}
