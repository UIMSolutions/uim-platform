/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Base of the console controllers: page model of the caller, messages,
/// redirects and the handling of refused changes.
///
/// The console shares the session cookie (HttpOnly, SameSite=Strict) with the
/// REST API, and the SecurityGate verifies it with every request: locks, role
/// changes and password resets apply at once. Changes must come from the own
/// origin (requireSameOrigin) in every authMode.
module uim.platform.kyma.presentation.web.controller;

import vibe.http.common : Cookie;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// What all console controllers share.
class WebContext {
  KymaConfig config;
  KymaPorts ports;
  SecurityGate gate;
  ResourceRegistry registry;
  WebAssets assets;
  string fioriUrl; /// "" = no Fiori app

  this(KymaConfig config, KymaPorts ports, SecurityGate gate, ResourceRegistry registry, string fioriUrl) {
    this.config = config;
    this.ports = ports;
    this.gate = gate;
    this.registry = registry;
    this.fioriUrl = fioriUrl;
    this.assets = new WebAssets;
  }
}

abstract class WebController {
  protected enum languageCookie = "kyma_language";
  protected enum flashCookie = "kyma_flash";
  /// Rows of a page of a list.
  protected enum size_t rowsPerPage = 50;

  protected WebContext context;
  protected string base;

  this(WebContext context) {
    this.context = context;
    this.base = context.config.consolePath;
  }

  abstract void registerRoutes(URLRouter router);

  protected KymaPorts ports() {
    return context.ports;
  }

  // ── cookies ───────────────────────────────────────────────────────────

  protected void setCookie(HTTPServerRequest req, HTTPServerResponse res, string name, string value, long maxAge) @trusted {
    auto c = res.setCookie(name, value, base, Cookie.Encoding.raw); // the values are ASCII
    c.httpOnly = true;
    c.sameSite = Cookie.SameSite.strict;
    c.secure = req.tls || req.headers.get("X-Forwarded-Proto", "") == "https";
    if (maxAge > 0)
      c.maxAge = maxAge;
    else // delete the cookie; vibe.d does not write a Max-Age of 0
      c.expires = "Thu, 01 Jan 1970 00:00:00 GMT";
  }

  // ── page model ────────────────────────────────────────────────────────

  /// Everything a page needs that does not depend on the caller.
  protected WebPage barePage(HTTPServerRequest req, HTTPServerResponse res, string userLanguage = "") {
    auto page = new WebPage;
    page.base = base;
    page.assets = context.assets.revision;
    page.path = req.requestURI;
    page.mode = context.config.authMode;
    page.fioriUrl = context.fioriUrl;
    auto chosen = req.cookies.get(languageCookie, "");
    page.lang = supportedLanguages.canFind(userLanguage) ? userLanguage : supportedLanguages.canFind(chosen) ? chosen
      : preferredLanguage(req.headers.get("Accept-Language", ""));

    auto flash = req.cookies.get(flashCookie, "");
    auto bar = flash.indexOf('|');
    if (bar > 0 && !isHtmx(req)) {
      page.flashKind = ["success", "danger", "warning", "info"].canFind(flash[0 .. bar]) ? flash[0 .. bar] : "info";
      page.flash = flash[bar + 1 .. $];
      setCookie(req, res, flashCookie, "", 0);
    }

    res.headers["Content-Language"] = page.lang;
    res.headers["Cache-Control"] = "no-store";
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Referrer-Policy"] = "same-origin";
    res.headers["Content-Security-Policy"] = "default-src 'self'; img-src 'self' data:; object-src 'none'; "
      ~ "base-uri 'none'; form-action 'self'; frame-ancestors 'none'";
    return page;
  }

  /// The page of an authenticated caller who may read. null: the answer has been
  /// written (login, password change or an error).
  protected WebPage pageOf(HTTPServerRequest req, HTTPServerResponse res, bool pendingPassword = false) {
    RequestIdentity who;
    try
      who = context.gate.authenticate(req);
    catch (KymaException e) {
      if (context.config.authMode != AuthMode.jwt) {
        res.writeBody(e.msg, e.status, "text/plain; charset=utf-8"); // the approuter handles the login
        return null;
      }
      if (e.code == "CrossSiteRequest") {
        problem(res, barePage(req, res), 403, "errorCrossSiteRequest");
        return null;
      }
      if (e.code != "LoginRequired")
        setFlash(req, res, "warning", barePage(req, res).t("error" ~ errorCode(e)));
      goTo(req, res, base ~ "/login");
      return null;
    }
    auto page = barePage(req, res, who.account.language);
    page.identity = who;
    page.tenantName = ports.tenantDirectory.nameOf(who.tenantId);
    if (!pendingPassword && who.account.mustChangePassword) {
      goTo(req, res, base ~ "/password");
      return null;
    }
    if (!pendingPassword && !page.can(viewerScope)) {
      problem(res, page, 403, "errorNoPermissions");
      return null;
    }
    return page;
  }

  /// pageOf for a change.
  protected WebPage pageOfChange(HTTPServerRequest req, HTTPServerResponse res, bool pendingPassword = false) {
    auto page = pageOf(req, res, pendingPassword);
    if (page is null || isOwnOrigin(req))
      return page;
    problem(res, page, 403, "errorCrossSiteRequest");
    return null;
  }

  protected static bool isOwnOrigin(HTTPServerRequest req) {
    try
      requireSameOrigin(req);
    catch (KymaException)
      return false;
    return true;
  }

  protected bool allowed(HTTPServerResponse res, WebPage page, bool granted) {
    if (!granted)
      problem(res, page, 403, "errorForbidden");
    return granted;
  }

  /// A page with nothing but a message.
  protected void problem(HTTPServerResponse res, WebPage page, int status, string messageKey) @trusted {
    page.title = page.t("fail_" ~ status.to!string);
    auto message = page.t(messageKey);
    res.statusCode = status;
    res.render!("problem.dt", page, message);
  }

  // ── htmx, redirects, messages ─────────────────────────────────────────

  protected static bool isHtmx(HTTPServerRequest req) {
    return req.headers.get("HX-Request", "") == "true";
  }

  /// Does htmx ask for a part of the page? (Restoring the history needs all of it.)
  protected static bool wantsPart(HTTPServerRequest req) {
    return isHtmx(req) && req.headers.get("HX-History-Restore-Request", "") != "true";
  }

  /// Redirect the whole browser page, also from an htmx request.
  protected static void goTo(HTTPServerRequest req, HTTPServerResponse res, string target) {
    if (isHtmx(req)) {
      res.headers["HX-Redirect"] = target;
      res.writeBody("", 200, "text/html; charset=utf-8");
    } else
      res.redirect(target);
  }

  /// The message is shown once, on the next page.
  protected void setFlash(HTTPServerRequest req, HTTPServerResponse res, string kind, string message) @trusted {
    import std.range : take;
    import std.uri : encodeComponent;

    setCookie(req, res, flashCookie, kind ~ "|" ~ encodeComponent(message.take(300).to!string), 60);
  }

  protected void back(HTTPServerRequest req, HTTPServerResponse res, string target, string kind, string message) {
    setFlash(req, res, kind, message);
    goTo(req, res, target);
  }

  /// Run a change. Returns the message for the user if it is refused, else "".
  protected string attempt(WebPage page, ref int status, scope void delegate() @safe action) {
    string message;
    reportingErrors(action, (int s, string code, string detail) {
      status = s;
      message = refusal(page, s, code, detail);
    });
    return message;
  }

  /// The translated text of an error code, else the general one with the detail.
  protected string refusal(WebPage page, int status, string code, string detail) {
    if (code == "PasswordPolicy")
      return page.t("passwordRule", context.config.accessPolicy.minPasswordLength.to!string);
    if (hasWebText(page.lang, "error" ~ code))
      return page.t("error" ~ code);
    auto known = hasWebText(page.lang, "fail_" ~ status.to!string) ? status : 400;
    return page.t("fail_" ~ known.to!string) ~ (status < 500 && detail.length > 0 ? ": " ~ detail : "");
  }

  /// A field of a posted form ("" if missing or the form is malformed).
  protected static string posted(HTTPServerRequest req, string name) @trusted {
    return req.form.get(name, "");
  }

  protected static string[] postedAll(HTTPServerRequest req, string name) @trusted {
    return req.form.getAll(name).filter!(v => v.length > 0).map!(v => v.idup).array;
  }

  // ── lists and objects ─────────────────────────────────────────────────

  /// Filter, sort (by the first column) and page the rows, then show the list
  /// or, for htmx, only its table.
  protected void showList(HTTPServerRequest req, HTTPServerResponse res, WebPage page, ListView list) @trusted {
    list.query = req.query.get("q", "").strip;
    list.status = req.query.get("status", "");
    list.statuses = list.rows.map!(r => r.status).filter!(s => s.length > 0).array.sort.uniq.array;
    auto needle = list.query.toLower;
    auto found = list.rows.filter!(r => (list.status.length == 0 || r.status == list.status) && matches(r, needle)).array;
    found.sort!((a, b) => a.cells[0].text.toLower < b.cells[0].text.toLower);

    list.total = found.length;
    list.pages = max(1, (list.total + rowsPerPage - 1) / rowsPerPage);
    size_t wanted = 1;
    try
      wanted = req.query.get("page", "1").to!uint;
    catch (Exception) {
    }
    list.number = min(max(wanted, 1), list.pages);
    auto first = (list.number - 1) * rowsPerPage;
    list.rows = found[first .. min(list.total, first + rowsPerPage)];
    list.filter = "?q=" ~ page.url(list.query) ~ "&status=" ~ page.url(list.status);
    if (wantsPart(req))
      res.render!("list_table.dt", page, list);
    else
      res.render!("list.dt", page, list);
  }

  protected static bool matches(const RowView row, string needle) {
    return needle.length == 0 || row.cells.any!(c => c.kind != "time" && (c.text.toLower.canFind(needle)
        || c.sub.toLower.canFind(needle) || c.texts.any!(x => x.toLower.canFind(needle))));
  }

  protected static void showObject(HTTPServerResponse res, WebPage page, ObjectView view) @trusted {
    res.render!("object.dt", page, view);
  }

  protected static CellView badge(WebPage page, string status) {
    return status.length == 0 ? CellView() : CellView("badge", page.enumText(status), css: WebPage.statusColor(status));
  }

  protected static CellView yesNo(WebPage page, bool value) {
    return CellView("bool", page.t(value ? "yes" : "no"), flag: value);
  }

  protected static CellView time(long stdTime) {
    return CellView("time", isoText(stdTime));
  }

  /// Who created and changed an entity, and when.
  protected static FactView[] history(TEntity)(WebPage page, const TEntity e) {
    return [
      FactView(page.t("field_createdAt"), CellView("time", isoText(e.createdAt.stdTime), idText(e.createdBy))),
      FactView(page.t("field_updatedAt"), CellView("time", isoText(e.updatedAt.stdTime), idText(e.updatedBy)))
    ];
  }
}
