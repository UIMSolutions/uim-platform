/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The central search of the header (ISearch): patients (name, identifier, date
/// of birth, phone, e-mail), their encounters, conditions, observations and
/// medication requests, the master data and — for administrators — users, roles
/// and (in the provider tenant) tenants. Case insensitive; exact and prefix
/// matches of names rank first. Password hashes are never searched.
module uim.platform.health_fhir.application.services.search;

import std.uni : toLower;
import uim.platform.health_fhir;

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
  protected HealthFhirRepositories repos;
  protected HealthFhirPolicy policy;

  this(HealthFhirRepositories repos, HealthFhirPolicy policy) {
    this.repos = repos;
    this.policy = policy;
  }

  SearchHit[] search(TenantId t, string text, size_t top, const Caller caller) {
    caller.require(readScope);
    auto term = text.strip.toLower;
    if (term.length == 0)
      return null;
    SearchHit[] hits;
    void hit(string type, string id, string title, string description, int score, string patientId = "") {
      if (score > 0)
        hits ~= SearchHit(type, id, title, description, score, patientId);
    }

    string joined(const string[] parts...) {
      return parts.filter!(p => p.length > 0).join(" · ");
    }

    string[string] patients;
    foreach (p; repos.patients.findAll(t)) {
      patients[p.id.value] = p.label;
      auto spoken = p.givenNames ~ " " ~ p.family; // "Ada Lovelace" as well as "Lovelace, Ada"
      hit("patient", p.id.value, p.label, joined(p.birthDate, p.identifier, p.city), max(matchScore(term, p.label, p.id.value,
          p.identifier, p.birthDate, p.email, p.phone), matchScore(term, spoken, "")), p.id.value);
    }
    foreach (p; repos.practitioners.findAll(t))
      hit("practitioner", p.id.value, p.label, joined(p.qualification, p.identifier), max(matchScore(term, p.label, p.id.value,
          p.qualification, p.identifier, p.email), matchScore(term, p.givenNames ~ " " ~ p.family, "")) * 9 / 10);
    foreach (o; repos.organizations.findAll(t))
      hit("organization", o.id.value, o.label, joined(o.organizationType, o.city), matchScore(term, o.label, o.id.value,
          o.organizationType, o.identifier, o.city) * 9 / 10);
    foreach (m; repos.medications.findAll(t))
      hit("medication", m.id.value, m.label, joined(m.code, m.form), matchScore(term, m.label, m.id.value, m.code, m.ingredient,
          m.lotNumber) * 9 / 10);
    /// The records of a patient: who it is about says the description.
    void records(E)(E[] items, string delegate(E) @safe about) {
      foreach_reverse (e; items)
        hit(termOf!E, e.id.value, e.label, joined(patients.get(e.patientId.value, ""), about(e)), matchScore(term, e.label,
            e.id.value, about(e)) / 2, e.patientId.value);
    }

    records(repos.encounters.findAll(t), (Encounter e) => joined(e.reason, e.startsAt));
    records(repos.conditions.findAll(t), (Condition c) => joined(c.code, cast(string) c.clinicalStatus));
    records(repos.observations.findAll(t), (Observation o) => joined(o.code, observationResult(o), o.effectiveAt));
    string[string] medications;
    foreach (m; repos.medications.findAll(t))
      medications[m.id.value] = m.label;
    foreach_reverse (r; repos.medicationRequests.findAll(t)) {
      auto title = r.medicationText.length ? r.medicationText : medications.get(r.medicationId.value, r.medicationId.value);
      hit("medicationRequest", r.id.value, title, joined(patients.get(r.patientId.value, ""), r.dosage), matchScore(term, title,
          r.id.value, r.dosage, r.reason) / 2, r.patientId.value);
    }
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
  assert(matchScore("ada lovelace", "Ada Lovelace", "x") == 100 && matchScore("ada", "Ada Lovelace", "x") == 80);
  assert(matchScore("love", "Ada Lovelace", "x") == 60 && matchScore("p1", "Z", "p1") == 40);
  assert(matchScore("demo", "x", "y", "a demo") == 20 && matchScore("zzz", "x", "y") == 0);
}
