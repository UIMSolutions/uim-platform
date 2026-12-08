/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// GtkD desktop GUI entry point.
///
///   dub run --config=gui -- [--tenant=<id>] [--storage=file --data-file=<path>] [--refresh=<seconds>]
module gui;

import uim.platform.alert_notification;
import uim.platform.alert_notification.presentation.gui;

version (unittest) {
} else {
  int main(string[] argv) {
    auto a = CliArgs.parse(argv[1 .. $]);
    Json[string] o = cliOverrides(a);
    auto config = loadAnsConfig(o, a.opt("config-dir", "config"));
    auto container = new AnsContainer(config);
    container.audit.log = false;
    auto tenant = a.opt("tenant", config.defaultTenant);
    container.bootstrapTenant(tenant);
    auto refresh = cast(uint) a.intOpt("refresh", config.storage.kind == "memory" ? 0 : 5);
    return runAnsGui(container, tenant, a.opt("user", "gui"), argv[0 .. 1], refresh);
  }
}
