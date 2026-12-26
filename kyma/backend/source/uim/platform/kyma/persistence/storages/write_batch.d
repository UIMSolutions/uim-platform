/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Deferred snapshot writes.
module uim.platform.kyma.persistence.storages.write_batch;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Collects the changed stores while a batch runs and writes each once at the
/// end. Batches nest; the outermost one writes. Without a batch changes are
/// written immediately.
class SnapshotWriteBatch : IWriteBatch {
  protected int _depth;
  protected void delegate() @safe[string] _pending;

  bool isOpen() const {
    return _depth > 0;
  }

  /// True if the collection has unwritten changes.
  bool isPending(string collection) const {
    return (collection in _pending) !is null;
  }

  /// Write now, or at the end of the running batch.
  void write(string collection, void delegate() @safe writer) {
    if (isOpen)
      _pending[collection] = writer;
    else
      writer();
  }

  void run(scope void delegate() @safe action) {
    _depth++;
    // also after an exception: the changes are already visible in memory
    scope (exit) {
      if (--_depth == 0)
        flush();
    }
    action();
  }

  protected void flush() {
    auto writers = _pending;
    _pending = null;
    foreach (w; writers)
      w();
  }
}
