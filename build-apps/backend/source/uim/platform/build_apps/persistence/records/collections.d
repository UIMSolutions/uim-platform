/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Collections of the document store. Every record carries its id, tenant and
/// audit attributes; references are plain ids (they can therefore be filtered
/// without mapping). Credentials are stored sealed.
module uim.platform.build_apps.persistence.records.collections;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

enum Collections : string {
  applications = "ba.applications",
  pages = "ba.pages",
  components = "ba.components",
  entities = "ba.entities",
  connections = "ba.connections",
  flows = "ba.flows",
  builds = "ba.builds",
  members = "ba.members",
  tenants = "ba.tenants",
  roles = "ba.roles",
  users = "ba.users",
  logs = "ba.logs"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
