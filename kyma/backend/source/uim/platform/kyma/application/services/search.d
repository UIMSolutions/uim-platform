/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Central search over all resources of a tenant. Names count more than other fields.
module uim.platform.kyma.application.services.search;

import std.range : take;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class SearchService : ISearchService {
  protected KymaRepositories repos;

  this(KymaRepositories repos) {
    this.repos = repos;
  }

  SearchHit[] search(KymaCaller caller, string query, size_t limit = 50) {
    caller.require(viewerScope);
    auto needle = query.strip.toLower;
    if (needle.length == 0)
      return null;

    static struct Ranked {
      int rank;
      SearchHit hit;
    }

    Ranked[] found;
    void offer(string type, string id, string name, string description, string context, string status) {
      auto n = name.toLower;
      int rank;
      if (n == needle)
        rank = 0;
      else if (n.startsWith(needle))
        rank = 1;
      else if (n.canFind(needle))
        rank = 2;
      else if (id.toLower == needle || context.toLower.canFind(needle) || description.toLower.canFind(needle))
        rank = 3;
      else
        return;
      found ~= Ranked(rank, SearchHit(type, id, name, description, context, status));
    }

    auto t = caller.tenantId;
    foreach (e; repos.environments.findByTenant(t))
      offer("environment", e.id.value, e.name, e.description, e.region, enumText(e.status));
    foreach (e; repos.namespaces.findByTenant(t))
      offer("namespace", e.id.value, e.name, e.description, "", enumText(e.status));
    foreach (e; repos.functions.findByTenant(t))
      offer("function", e.id.value, e.name, e.description, e.namespaceName, enumText(e.status));
    foreach (e; repos.apiRules.findByTenant(t))
      offer("apirule", e.id.value, e.name, "", e.host, enumText(e.status));
    foreach (e; repos.serviceInstances.findByTenant(t))
      offer("serviceinstance", idText(e.id), e.name, e.serviceOfferingName ~ " " ~ e.servicePlanName,
        e.namespaceName, enumText(e.status));
    foreach (e; repos.serviceBindings.findByTenant(t))
      offer("servicebinding", idText(e.id), e.name, e.serviceInstanceName, e.namespaceName, enumText(e.status));
    foreach (e; repos.subscriptions.findByTenant(t))
      offer("subscription", e.id.value, e.name, e.source ~ " " ~ e.eventTypes.join(" "), e.namespaceName, enumText(e.status));
    foreach (e; repos.modules.findByTenant(t))
      offer("module", e.id.value, e.name, "", e.version_, enumText(e.status));
    foreach (e; repos.applications.findByTenant(t))
      offer("application", idText(e.id), e.name, e.description, "", enumText(e.status));
    foreach (f; repos.files.findByTenant(t))
      offer("file", idText(f.id), f.name, f.description, f.folder, "");
    if (caller.has(userAdminScope)) {
      foreach (u; repos.users.findByTenant(t))
        offer("user", u.id.value, u.displayName, u.id.value, u.email, u.locked ? "locked" : "active");
      foreach (r; repos.roles.findByTenant(t))
        offer("role", r.id.value, r.name, r.description, "", "");
    }

    found.sort!((a, b) => a.rank != b.rank ? a.rank < b.rank
        : a.hit.name != b.hit.name ? a.hit.name < b.hit.name : a.hit.id < b.hit.id);
    return found.take(limit).map!(r => r.hit).array;
  }
}
