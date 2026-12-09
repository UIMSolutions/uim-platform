/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Release rules: the URL of a deployed application, which deployment a
/// rollback re-activates and the decisions on production deployments.
module uim.platform.build_code.domain.services.releases;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

/// Decision on a pending production deployment.
enum DeploymentDecision : string {
  approve = "approve",
  reject = "reject"
}

/// The domain of a platform's applications.
string platformDomain(Platform p) pure {
  final switch (p) {
  case Platform.cloudFoundry:
    return "cfapps.eu10.hana.ondemand.com";
  case Platform.kyma:
    return "kyma.ondemand.com";
  case Platform.abapCloud:
    return "abap.eu10.hana.ondemand.com";
  case Platform.neo:
    return "hana.ondemand.com";
  }
}

/// "https://<tenant>-<project>[-<landscape>].<platform domain>" (production without suffix).
string applicationUrl(string tenant, string projectName, Platform platform, Landscape landscape) pure {
  auto host = slugOf(tenant) ~ "-" ~ slugOf(projectName);
  if (!isProduction(landscape))
    host ~= "-" ~ (landscape == Landscape.development ? "dev" : "test");
  return "https://" ~ host ~ "." ~ platformDomain(platform);
}

/// The deployment a rollback of `current` re-activates: the newest
/// superseded deployment of the same target, created before it
/// (DeploymentStatus.init/isNull entity if there is none).
Deployment previousDeployment(const Deployment[] all, const Deployment current) @trusted {
  Deployment best;
  foreach (d; all) {
    if (d.id == current.id || d.target != current.target || d.status != DeploymentStatus.superseded)
      continue;
    if (d.activatedAt >= current.activatedAt && current.activatedAt > 0)
      continue;
    if (best.isNull || d.activatedAt > best.activatedAt)
      best = cast(Deployment) d;
  }
  return best;
}

///
unittest {
  assert(applicationUrl("acme", "Book Shop", Platform.cloudFoundry, Landscape.development)
      == "https://acme-book-shop-dev.cfapps.eu10.hana.ondemand.com");
  assert(applicationUrl("acme", "shop", Platform.kyma, Landscape.production) == "https://acme-shop.kyma.ondemand.com");
  Deployment a, b, c;
  foreach (i, ref d; [&a, &b, &c]) {
    (*d).id = DeploymentId("d" ~ i.to!string);
    (*d).projectId = ProjectId("p");
    (*d).activatedAt = 10 * (i + 1);
    (*d).status = DeploymentStatus.superseded;
  }
  c.status = DeploymentStatus.active;
  assert(previousDeployment([a, b, c], c).id == b.id);
  b.landscape = Landscape.test;
  assert(previousDeployment([a, b, c], c).id == a.id);
  assert(previousDeployment([c], c).isNull);
}
