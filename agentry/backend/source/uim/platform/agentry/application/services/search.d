/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search: names first, then ids, then other texts.
module uim.platform.agentry.application.services.search;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class SearchService : ISearch {
  /// One searchable resource: navigation key, OData set (for the scope), hits.
  struct Source {
    string type;
    string resource;
    SearchHit[] delegate(TenantId, string) @safe find;
  }

  protected Source[] sources;

  /// Make a resource searchable. title / description are read from the entity.
  void add(E)(string type, string resource, E[] delegate(TenantId) @safe list, string delegate(const E) @safe title,
    string delegate(const E) @safe description) {
    sources ~= Source(type, resource, (TenantId t, string term) {
      SearchHit[] hits;
      foreach (e; list(t)) {
        auto name = title(e), text = description(e);
        auto score = scoreOf(term, name, e.id.value, text);
        if (score)
          hits ~= SearchHit(type, e.id.value, name, text, score);
      }
      return hits;
    });
  }

  static int scoreOf(string term, string title, string id, string description) {
    auto t = title.toLower;
    if (t == term)
      return 100;
    if (t.startsWith(term))
      return 80;
    if (t.canFind(term))
      return 60;
    if (id.toLower.canFind(term))
      return 40;
    return description.toLower.canFind(term) ? 20 : 0;
  }

  SearchHit[] search(TenantId tenantId, string term, size_t limit, const string[] scopes) {
    auto needle = term.strip.toLower;
    if (needle.length == 0)
      return null;
    SearchHit[] hits;
    foreach (s; sources) {
      if (!scopes.canFind(accessTo(s.resource).read))
        continue;
      try
        hits ~= s.find(tenantId, needle);
      catch (AccessDeniedException) {
      } // e.g. the tenant registry outside of the provider tenant
    }
    hits.sort!((a, b) => a.score != b.score ? a.score > b.score : a.title < b.title);
    return hits.length > limit ? hits[0 .. limit] : hits;
  }
}

///
unittest {
  mixin(ShowTest!("SearchService"));

  auto s = new SearchService;
  auto mine = MobileDevice(TenantId("t1"), DeviceId("d1"));
  mine.deviceName = "Tech-01";
  mine.userEmail = "ada@example.com";
  s.add!MobileDevice("devices", "Devices", (TenantId t) => t.value == "t1" ? [mine] : [], (const MobileDevice d) => d.deviceName,
    (const MobileDevice d) => d.userEmail);
  s.add!UserAccount("users", "Users", (TenantId t) => [UserAccount(t, UserAccountId("tech"))], (const UserAccount u) => u.id.value,
    (const UserAccount u) => u.email);
  assert(s.search(TenantId("t1"), "TECH", 10, [readScope]).length == 1); // users need Admin
  assert(s.search(TenantId("t1"), "tech", 10, knownScopes)[0].type == "users"); // exact match first
  assert(s.search(TenantId("t1"), "example", 10, [readScope])[0].score == 20);
  assert(s.search(TenantId("t2"), "tech-01", 10, knownScopes).length == 0);
}
