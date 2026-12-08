/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line entry point. Uses the same container and storage as the server.
///
///   dub run --config=cli -- help
///   ./build/uim-feature-flags-cli seed --data-file=data/feature-flags.json
///   ./build/uim-feature-flags-cli flags --instance=web-shop-prod --database-file=data/feature-flags.db
///   ./build/uim-feature-flags-cli evaluate web-shop-prod dark-mode --identifier=ada --attributes=country=DE
///   ./build/uim-feature-flags-cli enable prod-dark-mode && ./build/uim-feature-flags-cli notifications --lang=de
module cli;

import uim.platform.feature_flags;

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
    FflContainer container;
    try {
      Json[string] o = cliOverrides(pre);
      if ("defaultLanguage" !in o && environment.get("LANG", "").toLower.startsWith("de"))
        o["defaultLanguage"] = "de";
      container = new FflContainer(loadFflConfig(o, pre.opt("config-dir", "config")));
      container.audit.log = false;
      container.bootstrapTenant(pre.opt("tenant", container.config.defaultTenant));
    } catch (Exception e) {
      stderr.writeln("error: ", e.msg);
      return 1;
    }
    auto exitCode = buildFflCli(container).run(argv[1 .. $]);
    try
      container.flushEvaluations(); // evaluations of this command (seed, evaluate) are kept
    catch (Exception e)
      stderr.writeln("warning: evaluation counters not written: ", e.msg);
    return exitCode;
  }
}
