/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A project template (scaffolding): type and tech stack of the new
/// project, the stages of its default pipeline and the BTP services it
/// needs (bound when a project is created from it). Deprecated templates
/// stay for existing projects but are not offered for new ones.
module uim.platform.build_code.domain.entities.project_template;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct ProjectTemplate {
  mixin TenantEntity!TemplateId;

  string name;
  string description;
  ProjectType projectType = ProjectType.cap;
  TechStack techStack = TechStack.capNodejs;
  string version_ = "1.0.0";
  string[] stages; /// stages of the default pipeline (build, test, deploy)
  string[] services; /// ServiceKind values bound to new projects
  bool builtIn; /// from the catalog
  bool deprecated_;

  void validate() const {
    requireId(id.value, "templateId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireSemVer(version_);
    normalizeStages(stages, true);
    foreach (s; services)
      parseDomainEnum!ServiceKind(s, "services");
  }
}

///
unittest {
  ProjectTemplate t;
  t.id = TemplateId("cap-bookshop");
  t.name = "CAP bookshop";
  t.stages = ["build", "test"];
  t.services = ["hana", "xsuaa"];
  t.validate();
  t.services = ["mainframe"];
  assert(failsWith(BcdErrorKind.invalid, () { t.validate(); }));
}
