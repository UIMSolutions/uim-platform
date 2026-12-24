/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Rights: the scopes a role grants, with what they allow and imply. The
/// role and right management (web UI, REST /rights) shows roles as a
/// matrix of rights; granting a right adds the rights it implies, revoking
/// it removes the rights that imply it (see grantScope / revokeScope).
module uim.platform.datasphere_composer.domain.services.rights;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct RightDefinition {
  string scope_; /// the scope (Read, Compose, Configure, Admin)
  string[] implies; /// rights granted with it
  string icon; /// tabler icon name (UI)
}

/// The rights in canonical order (also the columns of the matrix).
RightDefinition[] rightDefinitions() {
  return [
    RightDefinition(readScope, [], "eye"),
    RightDefinition(composeScope, [readScope], "player-play"),
    RightDefinition(configureScope, [readScope, composeScope], "settings"),
    RightDefinition(adminScope, [readScope], "shield-lock")
  ];
}

/// The label of a right in a language ("right.Configure").
string rightLabel(string language, string scope_) {
  return catalogText(language, "right." ~ scope_);
}

/// What a right allows, in a language ("right.Configure.text").
string rightDescription(string language, string scope_) {
  return catalogText(language, "right." ~ scope_ ~ ".text");
}

/// How a role holds a right: directly, only through another right, or not.
enum RightState {
  none,
  implied, /// granted because another granted right implies it
  granted
}

/// The state of every right for the scopes of a role.
RightState[string] rightStates(const string[] scopes) {
  auto normalized = normalizeScopes(scopes);
  RightState[string] states;
  foreach (d; rightDefinitions)
    states[d.scope_] = normalized.canFind(d.scope_) ? RightState.granted : RightState.none;
  // a right is only "implied" if dropping it would bring it back
  foreach (d; rightDefinitions)
    if (states[d.scope_] == RightState.granted)
      foreach (other; rightDefinitions)
        if (other.scope_ != d.scope_ && states[other.scope_] == RightState.granted && other.implies.canFind(d.scope_)) {
          states[d.scope_] = RightState.implied;
          break;
        }
  return states;
}

/// The scopes after switching one right on or off.
string[] toggleRight(const string[] scopes, string scope_, bool on) {
  return on ? grantScope(scopes, scope_) : revokeScope(scopes, scope_);
}

///
unittest {
  assert(rightDefinitions.map!(d => d.scope_).array == knownScopes);
  auto s = rightStates(["Configure"]);
  assert(s["Configure"] == RightState.granted && s["Compose"] == RightState.implied && s["Read"] == RightState.implied);
  assert(s["Admin"] == RightState.none);
  assert(rightStates(["Read"])["Read"] == RightState.granted);
  assert(toggleRight(["Read"], "Configure", true) == ["Read", "Compose", "Configure"]);
  assert(toggleRight(["Read", "Compose", "Configure"], "Compose", false) == ["Read"]);
  assert(rightLabel("de", "Admin") == "Administration" && rightLabel("en", "Read") == "Read");
}
