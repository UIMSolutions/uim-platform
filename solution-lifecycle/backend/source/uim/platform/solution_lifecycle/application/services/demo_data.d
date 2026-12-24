/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content for an empty tenant: archives of three applications (one in
/// three versions), a deployed solution with an update available, a
/// provided solution other tenants can subscribe to, a failed deployment
/// and a running one.
module uim.platform.solution_lifecycle.application.services.demo_data;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(SolutionLifecyclePorts ports, TenantId t, UserId actor) {
  auto system = Caller.system(actor.value);
  if (ports.archives.list(t, system).length > 0)
    throw SolutionLifecycleException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto developer = Caller.system("dana.developer");

  void archive(string id, string mtaId, string version_, string description, string modules, string resources, long size,
    string[] platforms) {
    ArchiveInput i;
    i.descriptor = `{"_schema-version": "3.3", "ID": "` ~ mtaId ~ `", "version": "` ~ version_ ~ `", "description": "`
      ~ description ~ `", "modules": ` ~ modules ~ `, "resources": ` ~ resources ~ `}`;
    i.fileSizeBytes = size;
    i.targetPlatforms = platforms;
    ports.archives.create(createCommand(t, developer, id, i));
    r.archives++;
  }

  /// Start an operation and advance it by the steps (negative: to its end).
  void follow(MtaOperation o, int steps = -1) {
    r.operations++;
    while (o.isActive && steps-- != 0)
      o = ports.operations.poll(t, o.id, developer);
  }

  MtaOperation deploy(string archiveId, string type, string space, string extension = "") {
    r.solutions++;
    return ports.solutions.deploy(DeployRequest(t, developer, archiveId, type, space, extension));
  }

  enum shop = `[{"name": "shop-srv", "type": "nodejs", "provides": [{"name": "shop-api"}], "requires": [{"name": "shop-db"}, {"name": "shop-uaa"}]},
    {"name": "shop-db-deployer", "type": "hdb", "requires": [{"name": "shop-db"}]},
    {"name": "shop-ui", "type": "approuter.nodejs", "requires": [{"name": "shop-api"}, {"name": "shop-uaa"}]}]`;
  enum shopResources = `[{"name": "shop-db", "type": "com.sap.xs.hdi-container"}, {"name": "shop-uaa", "type": "com.sap.xs.uaa"}]`;
  archive("shop-1.0.0", "com.example.shop", "1.0.0", "Web shop with product catalog", shop, shopResources, 18_350_080, ["CF"]);
  archive("shop-1.1.0", "com.example.shop", "1.1.0", "Web shop with product catalog and wish list", shop, shopResources,
    19_120_300, ["CF"]);
  archive("shop-1.2.0", "com.example.shop", "1.2.0", "Web shop with product catalog, wish list and vouchers", shop,
    shopResources, 19_870_112, ["CF"]);
  archive("invoicing-2.4.1", "com.example.invoicing", "2.4.1", "Invoicing for several tenants",
    `[{"name": "invoicing-srv", "type": "java", "provides": [{"name": "invoicing-api"}], "requires": [{"name": "invoicing-db"}]},
      {"name": "invoicing-ui", "type": "html5", "requires": [{"name": "invoicing-api"}]}]`,
    `[{"name": "invoicing-db", "type": "org.cloudfoundry.managed-service"}]`, 42_991_616, ["CF", "KYMA"]);
  archive("reporting-0.9.0", "com.example.reporting", "0.9.0-beta.2", "Reports and dashboards (beta)",
    `[{"name": "reporting-srv", "type": "nodejs", "provides": ["reporting-api"]},
      {"name": "reporting-content", "type": "com.sap.application.content", "requires": ["reporting-api"]}]`, `[]`,
    7_340_032, ["CF"]);

  follow(deploy("shop-1.0.0", "standard", "prod"));
  foreach (m; ports.solutions.listSolutions(t, system))
    follow(ports.solutions.update(UpdateMtaRequest(t, developer, m.id.value, "shop-1.1.0", ""))); // 1.2.0 is available
  follow(deploy("invoicing-2.4.1", "provided", "prod"));
  follow(deploy("reporting-0.9.0", "standard", "dev", `{"simulateFailure": true}`));
  follow(deploy("shop-1.2.0", "standard", "dev"), 2); // still running
  return r;
}
