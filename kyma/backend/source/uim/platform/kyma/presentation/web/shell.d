/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Overview, search, help, info, monitoring and the notifications of the right
/// sidebar:
///
///   GET {base}             POST {base}/reconcile
///   GET {base}/search?q=   GET {base}/help   GET {base}/info   GET {base}/monitoring
///   GET {base}/panel/notifications   POST {base}/panel/notifications/read
module uim.platform.kyma.presentation.web.shell;

import std.range : take;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Version of the service shown on the info page.
enum serviceVersion = "1.0.0";

class ShellPages : WebController {
  protected RequestMetrics metrics;
  protected RecentLog log;

  this(WebContext context, RequestMetrics metrics, RecentLog log) {
    super(context);
    this.metrics = metrics;
    this.log = log;
  }

  override void registerRoutes(URLRouter router) {
    router.get(base ~ "/assets/:file", &context.assets.serve);
    router.get(base, &overview);
    router.get(base ~ "/", &overview);
    router.post(base ~ "/reconcile", &reconcile);
    router.get(base ~ "/search", &search);
    router.get(base ~ "/help", &help);
    router.get(base ~ "/info", &info);
    router.get(base ~ "/monitoring", &monitoring);
    router.get(base ~ "/panel/notifications", &notifications);
    router.post(base ~ "/panel/notifications/read", &readNotifications);
    router.get(base ~ "/*", &unknown);
  }

  void unknown(HTTPServerRequest req, HTTPServerResponse res) {
    if (res.headerWritten)
      return;
    if (auto page = pageOf(req, res))
      problem(res, page, 404, "noPage");
  }

  // ── overview ──────────────────────────────────────────────────────────

  void overview(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    page.title = page.t("tabOverview");
    page.active = "overview";
    page.help = "help_overview";
    auto s = ports.statistics.statistics(page.identity.tenantId);

    KpiView total(string path, long count, string sub = "") {
      auto r = uiResource(path);
      return KpiView(page.t(r.label), count.to!string, sub, r.icon, page.listUrl(path), "bg-primary-lt");
    }

    string part(long count, string status) {
      return count.to!string ~ " · " ~ page.enumText(status);
    }

    auto totals = [
      total("environments", s.environments, part(s.environmentsRunning, "running")),
      total("functions", s.functions, part(s.functionsRunning, "running")),
      total("service-instances", s.serviceInstances, s.serviceBindings.to!string ~ " · " ~ page.t("tabServiceBindings")),
      total("applications", s.applications, part(s.applicationsConnected, "connected")),
      total("namespaces", s.namespaces), total("modules", s.modulesEnabled, page.enumText("enabled")),
      total("api-rules", s.apiRules), total("event-subscriptions", s.subscriptions, part(s.subscriptionsPaused, "paused"))
    ];

    KpiView state(string label, long count, string path, string status, string css) {
      return KpiView(page.t(label), count.to!string, "", uiResource(path).icon,
        page.listUrl(path) ~ (status.length > 0 ? "?status=" ~ status : ""), count > 0 ? css : "bg-secondary-lt");
    }

    auto states = [
      state("kpiPending", s.pendingReconciliation, "environments", "", "bg-blue-lt"),
      state("kpiFailed", s.functionsFailed, "functions", "error", "bg-red-lt")
    ];
    auto usage = ports.files.usage(page.identity.caller);
    auto nextExpiry = page.iso(s.nextExpiryAt);
    res.render!("overview.dt", page, totals, states, usage, nextExpiry);
  }

  void reconcile(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    Json report;
    int status;
    auto refused = attempt(page, status, () { report = context.registry.reconcile(page.identity); });
    back(req, res, base, refused.length > 0 ? "danger" : "success", refused.length > 0 ? refused
        : page.t("reconciled", fieldString(report, "advanced"), fieldString(report, "examined")));
  }

  // ── search, help, info, monitoring ────────────────────────────────────

  void search(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto query = req.query.get("q", "").strip;
    page.title = page.t("searchResults");
    auto hits = ports.search.search(page.identity.caller, query, 100)
      .filter!(h => page.targetUrl(h.type, h.id).length > 0).array;
    res.render!("search.dt", page, query, hits);
  }

  void help(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    page.title = page.t("help");
    page.active = "help";
    // the texts are markup of the embedded catalogs, never user input
    auto topics = ["Start", "Workloads", "Status", "Files", "Access", "Console"];
    res.render!("help.dt", page, topics);
  }

  void info(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    page.title = page.t("info");
    page.active = "info";
    auto c = context.config;
    FactView fact(string label, string text) {
      return FactView(label, CellView("text", text));
    }

    auto product = [
      fact(page.t("field_name"), c.serviceName), fact(page.t("colVersion"), serviceVersion),
      fact(page.t("license"), "Apache-2.0"), fact(page.t("authMode"), enumText(c.authMode)),
      fact(page.t("storage"), page.t(c.usesFileStorage ? "storageFile" : "storageMemory")),
      FactView("HTTP", yesNo(page, c.httpEnabled)), FactView("HTTPS", yesNo(page, c.httpsEnabled)),
      FactView(page.t("language"), CellView("badges", texts: supportedLanguages.map!(l => page.t("language_" ~ l)).array))
    ];
    auto session = [
      fact(page.t("userName"), page.user), fact(page.t("tenant"), page.tenant ~ " (" ~ idText(page.identity.tenantId) ~ ")"),
      FactView(page.t("providerTenant"), yesNo(page, ports.tenantDirectory.isProvider(page.identity.tenantId))),
      FactView(page.t("roles"), CellView("badges", texts: page.roles.dup)),
      FactView(page.t("lastLogin"), time(page.identity.account.lastLoginAt))
    ];
    auto interfaces = [
      ["REST", "/api/v1/resources"], ["OData v4", c.odataPath ~ "/$metadata"], ["Health", "/api/v1/health"]
    ];
    res.render!("info.dt", page, product, session, interfaces);
  }

  void monitoring(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null || !allowed(res, page, page.maintainsTenants)) // the log spans all tenants
      return;
    page.title = page.t("monitoring");
    page.active = "monitoring";
    page.help = "help_monitoring";
    auto areas = metrics.areas;
    auto started = page.iso(metrics.startedAt);
    auto entries = log.recent;
    res.render!("monitoring.dt", page, areas, started, entries);
  }

  // ── right sidebar ─────────────────────────────────────────────────────

  void notifications(HTTPServerRequest req, HTTPServerResponse res) {
    if (auto page = pageOf(req, res))
      showNotifications(res, page);
  }

  void readNotifications(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    ports.notifications.markAllRead(page.identity.caller);
    showNotifications(res, page);
  }

  protected void showNotifications(HTTPServerResponse res, WebPage page) @trusted {
    auto all = ports.notifications.list(page.identity.caller);
    auto unread = all.count!(n => !n.read);
    auto items = all.take(8).array;
    res.render!("panel_notifications.dt", page, items, unread);
  }
}
