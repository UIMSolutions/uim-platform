/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.kyma.infrastructure.workers.reconcile_worker;

import core.time : seconds;
import vibe.core.core : Timer, setTimer;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Background task: periodically runs the reconciler for all active tenants
/// (inside the vibe.d event loop of the HTTP server).
class ReconcileWorker {
  protected IReconcileUseCase useCase;
  protected TenantId[] delegate() @safe tenants;
  protected Timer timer;

  /// `tenants` is asked before every run, so new tenants join and suspended ones leave.
  this(IReconcileUseCase useCase, TenantId[] delegate() @safe tenants) {
    this.useCase = useCase;
    this.tenants = tenants;
  }

  /// Start the periodic run. Does nothing if intervalSeconds <= 0.
  void start(int intervalSeconds) {
    if (intervalSeconds <= 0)
      return;
    timer = setTimer(intervalSeconds.seconds, () nothrow @safe {
      try
        runOnce();
      catch (Exception e)
        logError("kyma: reconciliation failed: %s", e.msg);
    }, true);
    logInfo("kyma: reconciler every %d s", intervalSeconds);
  }

  /// Reconcile all tenants once.
  void runOnce() {
    foreach (t; tenants()) {
      try {
        auto report = useCase.reconcile(t);
        foreach (change; report.changes)
          logInfo("kyma: [%s] %s", idText(t), change);
      } catch (Exception e) // one tenant must not stop the others
        logError("kyma: [%s] reconciliation failed: %s", idText(t), e.msg);
    }
  }

  void stop() {
    if (timer)
      timer.stop();
  }
}
