/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line entry point. Uses the same container and storage as the server.
///
///   dub run --config=cli -- help
///   ./build/uim-responsibility-cli seed --data-file=data/responsibility.json
///   ./build/uim-responsibility-cli teams --database-file=data/responsibility.db
///   ./build/uim-responsibility-cli determine po-approval --object=4500000123 --attributes='{"amount":250000}'
///   ./build/uim-responsibility-cli simulate sap.mm.PurchaseOrder --attributes='{"region":"EMEA"}' --at=2026-12-01
///   ./build/uim-responsibility-cli logs --severity=warning --lang=de
module cli;

import uim.platform.responsibility;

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
    RspContainer container;
    try {
      Json[string] o = cliOverrides(pre);
      if ("defaultLanguage" !in o && environment.get("LANG", "").toLower.startsWith("de"))
        o["defaultLanguage"] = "de";
      container = new RspContainer(loadRspConfig(o, pre.opt("config-dir", "config")));
      container.audit.log = false;
      container.bootstrapTenant(pre.opt("tenant", container.config.defaultTenant));
    } catch (Exception e) {
      stderr.writeln("error: ", e.msg);
      return 1;
    }
    return buildRspCli(container).run(argv[1 .. $]);
  }
}
