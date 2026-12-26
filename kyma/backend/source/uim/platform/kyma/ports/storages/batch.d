/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port: groups the writes of one use case.
module uim.platform.kyma.ports.storages.batch;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// The collections changed inside `run` are written once at its end instead of
/// after every single change. This is a write optimisation, not a transaction:
/// changes made before an exception stay.
interface IWriteBatch {
  void run(scope void delegate() @safe action);
}
