/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Which archive would update a solution?
module uim.platform.solution_lifecycle.domain.services.upgrades;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// The newest archive of the same MTA and namespace with a higher version
/// than the solution runs; MtaArchive.init if there is none.
MtaArchive updateFor(const Mta solution, MtaArchive[] archives) {
  MtaArchive best;
  foreach (a; archives)
    if (a.mtaId == solution.mtaId && a.namespace_ == solution.namespace_
      && compareVersions(a.mtaVersion, solution.mtaVersion) > 0
      && (best.isNull || compareVersions(a.mtaVersion, best.mtaVersion) > 0))
      best = a;
  return best;
}

///
unittest {
  MtaArchive[] archives;
  foreach (v; ["1.0.0", "1.10.0", "1.9.0"]) {
    MtaArchive a;
    a.id = MtaArchiveId(v);
    a.mtaId = "shop";
    a.mtaVersion = v;
    archives ~= a;
  }
  Mta m;
  m.mtaId = "shop";
  m.mtaVersion = "1.0.0";
  assert(updateFor(m, archives).mtaVersion == "1.10.0");
  m.mtaVersion = "1.10.0";
  assert(updateFor(m, archives).isNull);
  m.mtaVersion = "1.0.0";
  m.namespace_ = "dev";
  assert(updateFor(m, archives).isNull, "another namespace");
}
