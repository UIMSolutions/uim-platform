/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Collections of the document store. Every record carries its id, tenant and
/// audit attributes; references are plain ids (they can therefore be filtered
/// without mapping). Records keep their source attributes as JSON text.
module uim.platform.datasphere_composer.persistence.records.collections;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

enum Collections : string {
  providers = "dc.providers",
  products = "dc.products",
  rules = "dc.rules",
  configs = "dc.configs",
  mappings = "dc.mappings",
  records = "dc.records",
  profiles = "dc.profiles",
  runs = "dc.runs",
  tenants = "dc.tenants",
  roles = "dc.roles",
  users = "dc.users",
  logs = "dc.logs",
  files = "dc.files"
}

/// Every collection (offboarding a tenant removes its records in all).
string[] allCollections() {
  import std.traits : EnumMembers;

  string[] names;
  static foreach (m; EnumMembers!Collections)
    names ~= cast(string) m;
  return names;
}
