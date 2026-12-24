/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Simulated deployer: every step completes a quarter of the operation; no
/// platform is called. To see a failure, send the extension descriptor
/// {"simulateFailure": true}. A real deployer implements IDeploymentGateway
/// and is wired in the container.
module uim.platform.solution_lifecycle.infrastructure.clients.deployments;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class SimulatedDeploymentGateway : IDeploymentGateway {
  protected string domain;

  this(string domain = "apps.example.com") {
    this.domain = domain;
  }

  DeploymentStep step(const MtaOperation operation, const MtaModule[] modules) {
    DeploymentStep s;
    s.progressPercent = min(100, operation.progressPercent + 25);
    auto count = modules.length.to!string;
    auto phase = s.progressPercent / 25;
    if (phase == 2 && wantsFailure(operation.extensionDescriptor)) {
      s.progressPercent = operation.progressPercent;
      s.error = "Simulated failure (extension descriptor)";
      return s;
    }
    final switch (operation.operationType) {
    case OperationType.deploy:
    case OperationType.update:
      s.message = ["Archive unpacked and descriptor checked", "Services bound", "Staging " ~ count ~ " modules",
        "Started " ~ count ~ " modules"][clamp(phase, 1, 4) - 1];
      break;
    case OperationType.undeploy:
      s.message = ["Routes removed", "Stopped " ~ count ~ " modules", "Services unbound", "Modules deleted"][clamp(phase, 1, 4) - 1];
      break;
    case OperationType.subscribe:
      s.message = ["Provider contacted", "Dependencies resolved", "Tenant onboarded at the provider", "Route created"][clamp(phase, 1, 4) - 1];
      break;
    case OperationType.unsubscribe:
      s.message = ["Provider contacted", "Route removed", "Tenant offboarded at the provider", "Subscription removed"][clamp(phase, 1, 4) - 1];
      break;
    }
    s.finished = s.progressPercent >= 100;
    return s;
  }

  MtaModule[] deployedModules(const MtaOperation operation, const MtaModule[] modules) {
    MtaModule[] result;
    foreach (m; modules) {
      MtaModule d;
      d.name = m.name;
      d.moduleType = m.moduleType;
      d.providedInterfaces = m.providedInterfaces.dup;
      d.requiredDependencies = m.requiredDependencies.dup;
      d.state = ModuleState.started;
      // content modules have no route
      if (!["content", "deployer", "hdb"].any!(x => m.moduleType.toLower.canFind(x)))
        d.urls = ["https://" ~ hostName(operation.tenantId.value ~ "-" ~ m.name) ~ "." ~ domain];
      result ~= d;
    }
    return result;
  }

  void cancel(const MtaOperation operation) {
  }

  private static bool wantsFailure(string extension) {
    auto j = jsonOrUndefined(extension);
    return j.isObject && "simulateFailure" in j && j["simulateFailure"].type == Json.Type.bool_
      && j["simulateFailure"].get!bool;
  }

  private static string hostName(string text) {
    string host;
    foreach (char c; text.toLower)
      host ~= (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') ? c : '-';
    return host;
  }
}

///
unittest {
  auto g = new SimulatedDeploymentGateway;
  MtaOperation o;
  o.tenantId = TenantId("t");
  MtaModule m;
  m.name = "Shop.UI";
  m.moduleType = "html5";
  foreach (i; 1 .. 5) {
    auto s = g.step(o, [m]);
    assert(s.progressPercent == i * 25 && s.finished == (i == 4) && s.error == "" && s.message.length);
    o.progressPercent = s.progressPercent;
  }
  auto running = g.deployedModules(o, [m]);
  assert(running[0].state == ModuleState.started && running[0].urls == ["https://t-shop-ui.apps.example.com"]);
  o.progressPercent = 25;
  o.extensionDescriptor = `{"simulateFailure": true}`;
  assert(g.step(o, [m]).error.length && !g.step(o, [m]).finished);
}
