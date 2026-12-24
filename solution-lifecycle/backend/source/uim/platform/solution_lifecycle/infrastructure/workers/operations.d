/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Background worker (vibe.d timer): every operationIntervalSeconds the
/// active operations of the worker tenants and of every active tenant of the
/// registry advance by one step. Runs never overlap and never throw.
module uim.platform.solution_lifecycle.infrastructure.workers.operations;

import vibe.core.core : setTimer, Timer;
import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class OperationWorker {
  protected SolutionLifecyclePorts ports;
  protected string[] tenants;
  protected Timer timer;
  protected bool busy;
  protected HousekeepingMetrics metrics;

  this(SolutionLifecyclePorts ports, string[] tenants, HousekeepingMetrics metrics = null) {
    this.ports = ports;
    this.tenants = tenants;
    this.metrics = metrics !is null ? metrics : new HousekeepingMetrics;
  }

  /// Start the periodic runs (0 = disabled).
  void start(uint intervalSeconds) @trusted {
    if (intervalSeconds == 0)
      return;
    timer = setTimer(dur!"seconds"(intervalSeconds), () @safe nothrow { runOnce(); }, true);
  }

  /// Advance the operations of all tenants once; returns their number.
  size_t runOnce() nothrow {
    if (busy)
      return 0;
    busy = true;
    scope (exit)
      busy = false;
    size_t n;
    auto all = tenants.dup;
    try {
      foreach (t; ports.tenants.activeTenants())
        if (!all.canFind(t))
          all ~= t;
    } catch (Exception) {
    }
    foreach (t; all) {
      try
        n += ports.operations.advanceAll(TenantId(t));
      catch (Exception e) {
        metrics.errors++;
        try
          logServiceEvent("error", "advancing operations failed", Json(["tenant": Json(t), "error": Json(e.msg)]));
        catch (Exception) {
        }
      }
    }
    return n;
  }
}
