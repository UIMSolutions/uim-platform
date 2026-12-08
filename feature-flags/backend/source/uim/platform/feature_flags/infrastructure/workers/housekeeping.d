/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Background worker (vibe.d timer, same fiber scheduler as the server):
/// every housekeepingIntervalSeconds the housekeeping use case runs for all
/// worker tenants and every tenant with evaluations not yet written
/// (evaluation counters, audit log retention). Runs never overlap and never
/// throw.
module uim.platform.feature_flags.infrastructure.workers.housekeeping;

import vibe.core.core : setTimer, Timer;
import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

class HousekeepingWorker {
  protected FflPorts ports;
  protected string[] tenants;
  protected IEvaluationCounter counter;
  protected Timer timer;
  protected bool busy;
  HousekeepingMetrics metrics;

  this(FflPorts ports, string[] tenants, HousekeepingMetrics metrics = null, IEvaluationCounter counter = null) {
    this.ports = ports;
    this.tenants = tenants;
    this.counter = counter;
    this.metrics = metrics !is null ? metrics : new HousekeepingMetrics;
  }

  /// Start the periodic runs (0 = disabled).
  void start(uint intervalSeconds) @trusted {
    if (intervalSeconds == 0)
      return;
    timer = setTimer(dur!"seconds"(intervalSeconds), () @safe nothrow { runOnce(); }, true);
  }

  /// One run over all tenants.
  HousekeepingResult runOnce() nothrow {
    HousekeepingResult total;
    if (busy)
      return total;
    busy = true;
    scope (exit)
      busy = false;
    auto all = tenants.dup;
    if (counter !is null)
      try
        foreach (t; counter.tenants)
          if (!all.canFind(t))
            all ~= t;
      catch (Exception) {
      }
    foreach (t; all) {
      try {
        auto r = ports.housekeeping.run(TenantId(t), UserId(systemActor));
        total.add(r);
      } catch (Exception e) {
        metrics.errors++;
        try
          logServiceEvent("error", "housekeeping failed", Json(["tenant": Json(t), "error": Json(e.msg)]));
        catch (Exception) {
        }
      }
    }
    try
      metrics.record(total, nowStdTime());
    catch (Exception) {
    }
    return total;
  }
}
