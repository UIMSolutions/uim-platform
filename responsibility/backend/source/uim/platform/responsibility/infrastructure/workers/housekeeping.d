/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Background worker (vibe.d timer, same fiber scheduler as the server):
/// every housekeepingIntervalSeconds the housekeeping use case runs for all
/// worker tenants (audit log and run retention, run timeouts, idle clusters
/// and SQL warehouses). Runs never overlap and never throw.
module uim.platform.responsibility.infrastructure.workers.housekeeping;

import vibe.core.core : setTimer, Timer;
import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

class HousekeepingWorker {
  protected RspPorts ports;
  protected string[] tenants;
  protected Timer timer;
  protected bool busy;
  HousekeepingMetrics metrics;

  this(RspPorts ports, string[] tenants, HousekeepingMetrics metrics = null) {
    this.ports = ports;
    this.tenants = tenants;
    this.metrics = metrics !is null ? metrics : new HousekeepingMetrics;
  }

  /// Start the periodic runs (0 = disabled).
  void start(uint intervalSeconds) @trusted {
    if (tenants.length == 0 || intervalSeconds == 0)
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
    foreach (t; tenants) {
      try {
        auto r = ports.housekeeping.run(TenantId(t), UserId(systemActor));
        total.logEntries += r.logEntries;
        total.runs += r.runs;
        total.timedOutRuns += r.timedOutRuns;
        total.terminatedClusters += r.terminatedClusters;
        total.stoppedWarehouses += r.stoppedWarehouses;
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
