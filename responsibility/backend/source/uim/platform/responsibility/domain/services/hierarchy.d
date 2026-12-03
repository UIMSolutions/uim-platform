/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The team hierarchy (parentTeamId): ancestors for the escalation of
/// hierarchical rules and the cycle check when a team is moved.
module uim.platform.responsibility.domain.services.hierarchy;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// The ancestors of a team, the parent first; at most maxLevels, stops at
/// unknown teams and at cycles of inconsistent data.
TeamId[] ancestorsOf(TeamId team, scope TeamId delegate(TeamId) @safe parentOf, int maxLevels) {
  TeamId[] result;
  bool[string] seen = [team.value: true];
  auto current = team;
  while (result.length < maxLevels) {
    auto parent = parentOf(current);
    if (parent.isNull || parent.value in seen)
      break;
    seen[parent.value] = true;
    result ~= parent;
    current = parent;
  }
  return result;
}

/// Would placing the team below newParent create a cycle (newParent is the
/// team itself or one of its descendants)?
bool wouldCycle(TeamId team, TeamId newParent, scope TeamId delegate(TeamId) @safe parentOf) {
  if (newParent.isNull)
    return false;
  if (newParent == team)
    return true;
  return ancestorsOf(newParent, parentOf, int.max).canFind(team);
}

///
unittest {
  // finance ← ap ← ap-emea
  TeamId[string] parents = ["ap": TeamId("finance"), "ap-emea": TeamId("ap")];
  TeamId parentOf(TeamId t) {
    return parents.get(t.value, TeamId.init);
  }

  assert(ancestorsOf(TeamId("ap-emea"), &parentOf, 5) == [TeamId("ap"), TeamId("finance")]);
  assert(ancestorsOf(TeamId("ap-emea"), &parentOf, 1) == [TeamId("ap")]);
  assert(wouldCycle(TeamId("finance"), TeamId("ap-emea"), &parentOf) && wouldCycle(TeamId("ap"), TeamId("ap"), &parentOf));
  assert(!wouldCycle(TeamId("ap-emea"), TeamId("finance"), &parentOf) && !wouldCycle(TeamId("x"), TeamId.init, &parentOf));
  parents["finance"] = TeamId("ap-emea"); // inconsistent data: no endless loop
  assert(ancestorsOf(TeamId("ap"), &parentOf, 10).length == 2);
}
