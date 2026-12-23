/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port for grouping many writes (cascades, housekeeping, demo
/// data) so that the storage persists them at once:
/// the file store writes its snapshot once per batch, SQLite commits one
/// transaction. IDocumentStore itself is the shared port of uim.service.
module uim.platform.health_fhir.ports.storages.unit_of_work;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

interface IHealthFhirUnitOfWork {
  /// Run work; writes inside are persisted when the outermost batch ends
  /// (also if work throws — the file store keeps the in-memory state, SQLite
  /// rolls the transaction back).
  void batch(scope void delegate() @safe work);
}

/// Runs the work directly (stores that persist every write cheaply).
class ImmediateHealthFhirUnitOfWork : IHealthFhirUnitOfWork {
  void batch(scope void delegate() @safe work) {
    work();
  }
}
