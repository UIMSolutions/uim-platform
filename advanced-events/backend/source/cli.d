/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Command line entry point. Uses the same container and storage as the server.
///
///   dub run --config=cli -- help
///   ./build/uim-event-mesh-cli seed --data-file=data/event-mesh.json
///   ./build/uim-event-mesh-cli queues --lang=de
///   ./build/uim-event-mesh-cli publish orders/eu/created '{"orderId":"1"}' --broker=eu-prod
///   ./build/uim-event-mesh-cli receive eu-billing --ack
module cli;

import uim.platform.event_mesh;
import uim.service.presentation.cli : CliArgs;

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
    EventMeshContainer container;
    try {
      Json[string] o = cliOverrides(pre);
      if ("defaultLanguage" !in o && environment.get("LANG", "").toLower.startsWith("de"))
        o["defaultLanguage"] = "de";
      container = new EventMeshContainer(loadEventMeshConfig(o, pre.opt("config-dir", "config")));
      container.audit.log = false;
      container.bootstrapTenant(pre.opt("tenant", container.config.defaultTenant));
    } catch (Exception e) {
      stderr.writeln("error: ", e.msg);
      return 1;
    }
    return buildEventMeshCli(container).run(argv[1 .. $]);
  }
}
