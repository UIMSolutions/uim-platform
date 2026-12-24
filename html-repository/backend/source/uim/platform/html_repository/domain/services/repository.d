/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Pure rules of the repository model: route resolution, the deployability
/// of a version, the state of an application and the default caching of
/// static content.
module uim.platform.html_repository.domain.services.repository;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// The route that answers a request path: the longest matching enabled
/// source, the higher priority among equally long ones (then the older
/// route); AppRoute.init if none matches.
AppRoute resolveRoute(const AppRoute[] routes, string path) {
  AppRoute best;
  bool found;
  foreach (r; routes) {
    if (!r.matches(path))
      continue;
    if (!found || r.source.length > best.source.length || (r.source.length == best.source.length
        && r.priority > best.priority)) {
      best = r;
      found = true;
    }
  }
  return best;
}

/// The file path inside a version for a requested path: "" and folders
/// ("css/") are answered with the entry point of the folder.
string contentPathOf(string requested, string entryPoint) {
  auto p = normalizeFilePath(requested);
  if (p.length == 0)
    return entryPoint;
  if (requested.endsWith("/"))
    return p ~ "/" ~ baseFileName(entryPoint);
  return p;
}

/// Why a version cannot be deployed: "" if it can. Keys of the message
/// catalog; the deployment records the reason.
string deployBlocker(const AppVersion v, const AppFile[] files, const AppHost host, long hostBytesOfOtherApps) {
  if (!host.isActive)
    return "rule.hostSuspended";
  if (files.length == 0)
    return "rule.versionEmpty";
  if (!files.any!(f => f.path == v.entryPoint))
    return "rule.entryPointMissing";
  if (hostBytesOfOtherApps + files.map!(f => f.size).sum > host.sizeLimitBytes)
    return "rule.hostSizeLimit";
  return "";
}

/// The operation of activating a version: deploy for drafts, rollback for
/// deprecated versions.
DeploymentOperation operationOf(VersionStatus current) pure {
  return current == VersionStatus.deprecated_ ? DeploymentOperation.rollback : DeploymentOperation.deploy;
}

/// The newest version code of a list ("" if empty; semantic order).
string latestVersionCode(const AppVersion[] versions) {
  string latest;
  foreach (v; versions)
    if (latest.length == 0 || compareVersionCodes(v.versionCode, latest) > 0)
      latest = v.versionCode;
  return latest;
}

/// The Cache-Control of static content without a route value: HTML and the
/// entry point are revalidated (new deployments show at once), the other
/// files may be cached briefly (they are versioned by their ETag).
string defaultCacheControl(string path, string contentType, string entryPoint) {
  auto main = contentType.split(";")[0].strip.toLower;
  if (path == entryPoint || main == "text/html" || path.endsWith("manifest.json"))
    return "no-cache";
  return "public, max-age=300";
}

/// Usage of a host in percent of its size limit.
long usagePercent(long bytes, const AppHost host) {
  auto limit = host.sizeLimitBytes;
  return limit > 0 ? min(100, bytes * 100 / limit) : 0;
}

///
unittest {
  AppRoute root, orders, ordersV2;
  root.source = "/";
  root.appId = HtmlAppId("launchpad");
  orders.source = "/orders";
  orders.appId = HtmlAppId("orders");
  ordersV2.source = "/orders";
  ordersV2.appId = HtmlAppId("orders2");
  ordersV2.priority = 5;
  assert(resolveRoute([root, orders], "/orders/x.js").appId.value == "orders");
  assert(resolveRoute([root, orders], "/other").appId.value == "launchpad");
  assert(resolveRoute([orders, ordersV2], "/orders").appId.value == "orders2", "priority breaks ties");
  assert(resolveRoute([orders], "/x").isNull);
  assert(contentPathOf("", "index.html") == "index.html" && contentPathOf("/css/", "index.html") == "css/index.html"
      && contentPathOf("/a.js", "index.html") == "a.js");

  AppHost host;
  host.sizeLimitMb = 1;
  AppVersion v;
  v.entryPoint = "index.html";
  AppFile index, big;
  index.path = "index.html";
  index.size = 10;
  big.path = "big.bin";
  big.size = 2 * 1024 * 1024;
  assert(deployBlocker(v, [], host, 0) == "rule.versionEmpty");
  assert(deployBlocker(v, [big], host, 0) == "rule.entryPointMissing");
  assert(deployBlocker(v, [index, big], host, 0) == "rule.hostSizeLimit");
  assert(deployBlocker(v, [index], host, 0) == "");
  host.status = AppHostStatus.suspended;
  assert(deployBlocker(v, [index], host, 0) == "rule.hostSuspended");
  assert(operationOf(VersionStatus.deprecated_) == DeploymentOperation.rollback && operationOf(VersionStatus.draft) == DeploymentOperation.deploy);
  AppVersion a, b;
  a.versionCode = "1.10.0";
  b.versionCode = "1.9.0";
  assert(latestVersionCode([b, a]) == "1.10.0" && latestVersionCode([]) == "");
  assert(defaultCacheControl("index.html", "text/html", "index.html") == "no-cache"
      && defaultCacheControl("a.js", "application/javascript", "index.html").startsWith("public"));
}
