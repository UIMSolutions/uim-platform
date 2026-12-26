/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The web console: server-side rendered pages (views/*.dt) with tabler.io and
/// htmx. The left sidebar holds the navigation, the right one the context
/// (caller, permissions, notifications, help); both can be collapsed.
module uim.platform.kyma.presentation.web.console;

import vibe.http.router : URLRouter;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Register all pages below config.consolePath. The shell comes last: it answers
/// unknown paths.
void registerConsole(URLRouter router, WebContext context, RequestMetrics metrics, RecentLog log) {
  WebController[] controllers = [
    new SessionPages(context), new ResourcePages(context), new FilePages(context), new AdministrationPages(context),
    new ShellPages(context, metrics, log)
  ];
  foreach (c; controllers)
    c.registerRoutes(router);
}
