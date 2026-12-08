/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line entry point. Uses the same container and storage as the server.
///
///   dub run --config=cli -- help
///   ./build/uim-alert-notification-cli seed --data-file=data/alert-notification.json
///   ./build/uim-alert-notification-cli subscriptions --database-file=data/alert-notification.db
///   ./build/uim-alert-notification-cli send DeploymentFailed "Deployment of orders failed" --severity=error --tags=env=prod
///   ./build/uim-alert-notification-cli undelivered && ./build/uim-alert-notification-cli retry <delivery>
///   ./build/uim-alert-notification-cli logs --severity=warning --lang=de
module cli;

import uim.platform.alert_notification;

version (unittest) {
} else {
  int main(string[] argv) {
    import std.process : environment;
    import std.stdio : stderr;

    CliArgs pre;
    try
      pre = CliArgs.parse(argv[1 .. $]);
    catch (Exception e) {
      stderr.writeln("error: ", e.msg);
      return 2;
    }
    AnsContainer container;
    try {
      Json[string] o = cliOverrides(pre);
      if ("defaultLanguage" !in o && environment.get("LANG", "").toLower.startsWith("de"))
        o["defaultLanguage"] = "de";
      container = new AnsContainer(loadAnsConfig(o, pre.opt("config-dir", "config")));
      container.audit.log = false;
      container.bootstrapTenant(pre.opt("tenant", container.config.defaultTenant));
    } catch (Exception e) {
      stderr.writeln("error: ", e.msg);
      return 1;
    }
    return buildAnsCli(container).run(argv[1 .. $]);
  }
}
