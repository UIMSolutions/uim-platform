/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The latest log lines of the process for the monitoring page. Lines of
/// successful requests are left out: the metrics count them.
module uim.platform.service_manager.infrastructure.monitoring.recent_log;

import core.sync.mutex : Mutex;
import vibe.core.log : Logger, LogLine, LogLevel, registerLogger;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

struct RecentLogEntry {
  long at; /// std time
  string level;
  string text;
}

class RecentLog : Logger {
  protected Mutex mutex;
  protected RecentLogEntry[] entries;
  protected size_t maxEntries;
  protected RecentLogEntry current;

  this(size_t maxEntries = 200) {
    this.mutex = new Mutex;
    this.maxEntries = maxEntries;
    this.minLevel = LogLevel.info;
  }

  /// Start to receive the log of the process. Lines logged before (e.g. the
  /// generated password of the administrator) are not kept.
  static RecentLog attach() @trusted {
    auto log = new RecentLog;
    registerLogger(cast(shared) log);
    return log;
  }

  override void beginLine(ref LogLine line) {
    current = RecentLogEntry(nowStdTime(), line.level.to!string, "");
  }

  override void put(scope const(char)[] text) {
    current.text ~= text.idup;
  }

  override void endLine() @trusted {
    if (current.level == "info" && current.text.canFind(`"msg":"request"`))
      return;
    synchronized (mutex) {
      entries ~= current;
      if (entries.length > maxEntries)
        entries = entries[$ - maxEntries .. $].dup;
    }
  }

  /// Newest first.
  RecentLogEntry[] recent() @trusted {
    synchronized (mutex)
      return entries.retro.array;
  }
}

///
unittest {
  auto log = new RecentLog(2);
  foreach (text; ["a", `{"msg":"request"}`, "b", "c"]) {
    LogLine line;
    line.level = LogLevel.info;
    log.beginLine(line);
    log.put(text);
    log.endLine();
  }
  assert(log.recent.map!(e => e.text).array == ["c", "b"]);
}
