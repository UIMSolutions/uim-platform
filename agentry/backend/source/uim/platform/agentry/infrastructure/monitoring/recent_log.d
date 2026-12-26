/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Keeps the newest lines of the technical log for the monitoring page.
module uim.platform.agentry.infrastructure.monitoring.recent_log;

import core.sync.mutex : Mutex;
import vibe.core.log : Logger, LogLine, LogLevel, registerLogger;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct RecentLogEntry {
  long at; /// stdTime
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
  /// initial password of the administrator) are not kept.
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
