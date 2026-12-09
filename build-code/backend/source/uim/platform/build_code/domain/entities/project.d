/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A development project: an application under construction, scaffolded
/// from a template (type and tech stack), with its git repository, the
/// current application version and the owner. Archived projects keep their
/// history but cannot run pipelines or be deployed.
module uim.platform.build_code.domain.entities.project;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct Project {
  mixin TenantEntity!ProjectId;

  string name; /// unique per tenant
  string description;
  ProjectType projectType = ProjectType.cap;
  TechStack techStack = TechStack.capNodejs;
  TemplateId templateId; /// the template it was created from ("" = none)
  string repository; /// git URL
  string branch = "main"; /// default branch
  string version_ = "1.0.0"; /// application version (semantic version)
  string owner; /// responsible person or team
  ProjectStatus status = ProjectStatus.active;
  string[] labels;

  bool isActive() const {
    return status == ProjectStatus.active;
  }

  void validate() const {
    requireId(id.value, "projectId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireOptionalId(templateId.value, "templateId");
    requireRepositoryUrl(repository);
    requireBranch(branch);
    requireSemVer(version_);
    requireMaxLength(owner, 256, "owner");
    requireLabels(labels);
  }
}

///
unittest {
  Project p;
  p.id = ProjectId("bookshop");
  assert(failsWith(BcdErrorKind.invalid, () { p.validate(); }), "name required");
  p.name = "Bookshop";
  p.validate();
  assert(p.isActive);
  p.version_ = "1.0";
  assert(failsWith(BcdErrorKind.invalid, () { p.validate(); }), "semantic version");
  p.version_ = "1.0.0";
  p.repository = "ftp://x";
  assert(failsWith(BcdErrorKind.invalid, () { p.validate(); }), "repository URL");
}
