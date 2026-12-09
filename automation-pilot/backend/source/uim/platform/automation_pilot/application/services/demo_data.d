/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: the template catalog, four projects (a CAP
/// bookshop from a template with its bindings and CI pipeline, a Fiori
/// sales app, a mobile app and an archived legacy API), pipelines to
/// development, test and production, build jobs (succeeded, failed and one
/// still running), deployments (development active and superseded, a
/// production release awaiting a decision, a rollback), dev spaces (one
/// running) and Joule generations (one applied).
module uim.platform.automation_pilot.application.services.demo_data;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(AplPorts ports, TenantId t, UserId actor, long now = 0) {
  auto system = Caller.system(actor.value);
  if (ports.projects.list(t, system).length > 0)
    throw AplException.ruleViolation("rule.seedNotEmpty", t.value);
  if (now == 0)
    now = nowStdTime();
  SeedResult r;
  auto anna = Caller.system("anna.dev");
  auto tom = Caller.system("tom.ops");

  // ── templates and projects ──────────────────────────────────────────────
  r.templates = ports.templates.loadCatalog(t, system);
  void project(string id, string name, string template_, string type, string stack, string owner, string description,
    string version_) {
    ports.projects.create(createCommand(t, anna, id, ProjectInput(name, description, type, stack, template_,
        "https://github.com/acme/" ~ id, "main", version_, owner, "active", [])));
    r.projects++;
  }

  project("bookshop", "Bookshop", "cap-nodejs-fullstack", "", "", "team-books",
    "Catalog, orders and reviews of the online bookshop", "1.3.0");
  project("sales-orders", "Sales Orders", "fiori-elements-list-report", "", "", "team-sales",
    "List report and object page of the sales orders", "2.0.1");
  project("field-service", "Field Service App", "mdk-mobile", "", "", "team-mobile",
    "Offline work orders for technicians", "0.9.0");
  project("legacy-api", "Legacy Pricing API", "", "java", "spring-boot", "team-pricing",
    "Pricing service of the old shop, replaced by the bookshop", "4.2.7");
  r.bindings = ports.bindings.list(t, system).length;

  // ── pipelines ───────────────────────────────────────────────────────────
  PipelineId pipeline(string id, string projectId, string name, string trigger, string[] stages, string landscape,
    long interval = 0) {
    auto p = ports.pipelines.create(createCommand(t, anna, id, PipelineInput(projectId, name, "main", trigger,
        interval, stages, "cloud-foundry", landscape, true)));
    r.pipelines++;
    return p.id;
  }

  auto ci = PipelineId(ports.pipelines.list(t, system).filter!(p => p.projectId.value == "bookshop").front.id.value);
  auto release = pipeline("bookshop-release", "bookshop", "Release", "manual", ["build", "test", "deploy"], "production");
  auto nightly = pipeline("bookshop-nightly", "bookshop", "Nightly test", "scheduled", ["build", "test", "deploy"],
    "test", 24);
  auto sales = PipelineId(ports.pipelines.list(t, system).filter!(p => p.projectId.value == "sales-orders").front.id.value);

  // ── build jobs ──────────────────────────────────────────────────────────
  BuildJob runAll(PipelineId id, string commit, Caller who) {
    auto j = ports.pipelines.run(t, id, commit, PipelineTrigger.push, who);
    r.jobs++;
    foreach (_; j.stages)
      j = ports.jobs.report(t, j.id, "passed", "ok", who);
    return j;
  }

  // the bookshop is deployed to development twice (1.2.0 superseded by 1.3.0)
  ports.projects.update(updateCommand(t, anna, "bookshop", ProjectInput("", "", "", "", "", "", "", "1.2.0"), "version_"));
  runAll(ci, "4f2a9c1", anna);
  ports.projects.update(updateCommand(t, anna, "bookshop", ProjectInput("", "", "", "", "", "", "", "1.3.0"), "version_"));
  runAll(ci, "9b81d07", anna);
  // the nightly test deployment is rolled back to the previous build
  runAll(nightly, "4f2a9c1", tom);
  auto nightlyNew = runAll(nightly, "9b81d07", tom);
  ports.deployments.rollback(t, nightlyNew.deploymentId, "Regression in the order search", system);
  // the production release waits for the release manager
  runAll(release, "9b81d07", tom);
  r.deployments = ports.deployments.list(t, system).length;
  // a failed build of the sales app and one still running
  auto failed = ports.pipelines.run(t, sales, "c0ffee1", PipelineTrigger.push, anna);
  ports.jobs.report(t, failed.id, "passed", "compiled", anna);
  ports.jobs.report(t, failed.id, "failed", "OPA5 journey 'Create order' failed: button 'Save' not found", anna);
  r.jobs++;
  auto fieldCi = ports.pipelines.list(t, system).filter!(p => p.projectId.value == "field-service").front.id;
  ports.pipelines.run(t, fieldCi, "", PipelineTrigger.manual, tom);
  r.jobs++;
  r.pipelines = ports.pipelines.list(t, system).length;

  // ── archive the legacy API ──────────────────────────────────────────────
  ports.projects.update(updateCommand(t, system, "legacy-api", ProjectInput("", "", "", "", "", "", "", "", "",
      "archived"), "status"));

  // ── dev spaces ──────────────────────────────────────────────────────────
  void space(string id, string name, string projectId, string owner, string kind, bool running) {
    auto d = ports.devSpaces.create(createCommand(t, Caller.system(owner), id, DevSpaceInput(name, projectId, owner,
        kind, "medium", [], true)));
    if (running)
      ports.devSpaces.start(t, d.id, Caller.system(owner));
    r.devSpaces++;
  }

  space("anna-bookshop", "Bookshop (Anna)", "bookshop", "anna.dev", "fullStack", true);
  space("tom-mobile", "Field service (Tom)", "field-service", "tom.ops", "mobile", false);
  space("sales-ui", "Sales orders UI", "sales-orders", actor.value, "fiori", false);

  // ── Joule ───────────────────────────────────────────────────────────────
  auto model = ports.generations.create(createCommand(t, anna, "", GenerationInput("bookshop", "dataModel",
      "Books with title, author, price and stock; Authors with name and date of birth; Reviews with book, rating and comment")));
  ports.generations.decide(t, model.id, "apply", anna);
  ports.generations.create(createCommand(t, anna, "", GenerationInput("bookshop", "sampleData",
      "Books with title, author, price and stock")));
  ports.generations.create(createCommand(t, anna, "", GenerationInput("sales-orders", "uiPage",
      "Orders with customer, order date, net amount and status")));
  r.generations = 3;
  return r;
}
