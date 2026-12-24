/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): situation templates (name,
/// business object type, source system, labels), situations (title,
/// business object, processor), actions (target), automation rules and —
/// for administrators — users, roles and (in
/// the provider tenant) tenants. Case insensitive; exact and prefix matches
/// of names rank first. Password hashes are never searched.
module uim.platform.situation_automation.application.services.search;

import std.uni : toLower;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Most hits of one search.
enum size_t maxSearchHits = 50;

/// How well a term matches: 100 exact name, 80 name prefix, 60 in the name,
/// 40 in the id, 20 in the other texts, 0 no match.
int matchScore(string term, string name, string id, const string[] others...) {
  auto n = name.toLower;
  if (n == term)
    return 100;
  if (n.startsWith(term))
    return 80;
  if (n.canFind(term))
    return 60;
  if (id.toLower.canFind(term))
    return 40;
  foreach (o; others)
    if (o.toLower.canFind(term))
      return 20;
  return 0;
}

class SearchService : ISearch {
  protected SituationAutomationRepositories repos;
  protected SituationAutomationPolicy policy;

  this(SituationAutomationRepositories repos, SituationAutomationPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string templateId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, templateId);
    }

    string[string] templates;
    foreach (tpl; repos.templates.findAll(t)) {
      templates[tpl.id.value] = tpl.name;
      hit("template", tpl.id.value, tpl.name, cast(string) tpl.category ~ " · " ~ cast(string) tpl.severity ~ " · "
        ~ cast(string) tpl.status, matchScore(term, tpl.name, tpl.id.value, tpl.description, tpl.entityType,
          tpl.sourceSystem, tpl.labels.join(" ")), tpl.id.value);
    }
    foreach (x; repos.situations.findAll(t))
      hit("situation", x.id.value, x.name, templates.get(x.situationTemplateId.value, "") ~ (x.entityId.length
          ? " · " ~ x.entityId : "") ~ " · " ~ cast(string) x.status, max(matchScore(term, x.name, x.id.value,
          x.description, x.assignedTo, x.contextData), matchScore(term, x.entityId, x.entityId)) * (x.isClosed ? 5 : 9) / 10,
        x.situationTemplateId.value);
    foreach (a; repos.actions.findAll(t))
      hit("action", a.id.value, a.name, cast(string) a.actionType ~ (a.target.length ? " · " ~ a.target : ""),
        matchScore(term, a.name, a.id.value, a.description, a.target) * 8 / 10);
    foreach (r; repos.rules.findAll(t))
      hit("rule", r.id.value, r.name, templates.get(r.situationTemplateId.value, "") ~ " · " ~ cast(string) r.status,
        matchScore(term, r.name, r.id.value, r.description, r.conditionField, r.conditionValue) * 7 / 10,
        r.situationTemplateId.value);
    if (caller.has(adminScope)) {
      foreach (u; repos.users.findAll(t))
        hit("user", u.id.value, u.displayName.length ? u.displayName : u.id.value, u.id.value ~ (u.email.length
            ? " · " ~ u.email : ""), max(matchScore(term, u.displayName, u.id.value, u.email),
            matchScore(term, u.id.value, u.id.value)));
      foreach (r; repos.roles.findAll(t))
        hit("role", r.id.value, r.name, r.description, matchScore(term, r.name, r.id.value, r.description));
      if (t.value == policy.providerTenant)
        foreach (e; repos.tenants.findAll(t))
          hit("tenant", e.id.value, e.name, e.id.value ~ " · " ~ cast(string) e.plan ~ " · " ~ cast(string) e.status,
            max(matchScore(term, e.name, e.id.value, e.description, e.contactEmail), matchScore(term, e.id.value,
              e.id.value)));
    }
    hits.sort!((a, b) => a.score != b.score ? a.score > b.score : a.title < b.title);
    auto limit = min(top == 0 ? 20 : top, maxSearchHits);
    return hits.length > limit ? hits[0 .. limit] : hits;
  }
}

///
unittest {
  assert(matchScore("orders db", "Orders DB", "x") == 100 && matchScore("orders", "Orders DB", "x") == 80);
  assert(matchScore("db", "Orders DB", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("demo", "x", "y", "a demo") == 20 && matchScore("zzz", "x", "y") == 0);
}
