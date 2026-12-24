/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// In-memory content cache (IContentCache): least recently used entries are
/// evicted when the capacity is exceeded; entries larger than the entry
/// limit are not kept. Counts hits and misses per tenant. Thread safe.
module uim.platform.html_repository.persistence.storages.content_cache;

import core.sync.mutex : Mutex;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class MemoryContentCache : IContentCache {
  private struct Entry {
    string tenant;
    CachedContent content;
    ulong used; /// tick of the last access (LRU)
  }

  private Entry[string] entries;
  private long[string] hits, misses;
  private long bytes;
  private ulong tick;
  private long capacity;
  private long maxEntryBytes;
  private Mutex lock;

  /// capacityBytes: all entries; maxEntryBytes: one entry (0 = capacity / 8).
  this(long capacityBytes = 64L * 1024 * 1024, long maxEntryBytes = 0) @trusted {
    capacity = capacityBytes;
    this.maxEntryBytes = maxEntryBytes > 0 ? maxEntryBytes : capacityBytes / 8;
    lock = new Mutex;
  }

  private static string keyOf(TenantId t, AppVersionId versionId, string path) {
    return t.value ~ "\x1f" ~ versionId.value ~ "\x1f" ~ path;
  }

  CachedContent get(TenantId t, AppVersionId versionId, string path) @trusted {
    lock.lock();
    scope (exit)
      lock.unlock();
    if (auto e = keyOf(t, versionId, path) in entries) {
      e.used = ++tick;
      hits[t.value]++;
      return e.content;
    }
    misses[t.value]++;
    return CachedContent.init;
  }

  void put(TenantId t, AppVersionId versionId, CachedContent content) @trusted {
    auto size = cast(long) content.content.length;
    if (capacity <= 0 || size > maxEntryBytes || content.isNull)
      return;
    lock.lock();
    scope (exit)
      lock.unlock();
    auto key = keyOf(t, versionId, content.path);
    if (auto old = key in entries)
      bytes -= old.content.content.length;
    entries[key] = Entry(t.value, content, ++tick);
    bytes += size;
    while (bytes > capacity && entries.length > 1)
      evictOldest(key);
  }

  size_t purgeTenant(TenantId t) @trusted {
    lock.lock();
    scope (exit)
      lock.unlock();
    string[] keys;
    foreach (k, e; entries)
      if (e.tenant == t.value)
        keys ~= k;
    foreach (k; keys) {
      bytes -= entries[k].content.content.length;
      entries.remove(k);
    }
    return keys.length;
  }

  ContentCacheStats stats(TenantId t) @trusted {
    lock.lock();
    scope (exit)
      lock.unlock();
    ContentCacheStats s;
    foreach (e; entries)
      if (e.tenant == t.value) {
        s.entries++;
        s.bytes += e.content.content.length;
      }
    s.hits = hits.get(t.value, 0);
    s.misses = misses.get(t.value, 0);
    s.capacityBytes = capacity;
    return s;
  }

  /// Remove the least recently used entry (not keep).
  private void evictOldest(string keep) {
    string oldest;
    ulong at = ulong.max;
    foreach (k, e; entries)
      if (k != keep && e.used < at) {
        at = e.used;
        oldest = k;
      }
    if (oldest.length == 0)
      return;
    bytes -= entries[oldest].content.content.length;
    entries.remove(oldest);
  }
}

///
unittest {
  auto c = new MemoryContentCache(10, 6);
  auto t = TenantId("t"), v = AppVersionId("v");
  CachedContent item(string path, size_t size) {
    return CachedContent(AppFileId(path), path, "text/plain", "\"e\"", new immutable(ubyte)[size]);
  }

  assert(c.get(t, v, "a").isNull);
  c.put(t, v, item("a", 4));
  c.put(t, v, item("b", 4));
  assert(!c.get(t, v, "a").isNull, "a is used now");
  c.put(t, v, item("c", 4)); // evicts b (least recently used)
  assert(c.get(t, v, "b").isNull && !c.get(t, v, "c").isNull);
  c.put(t, v, item("big", 7)); // larger than an entry may be
  assert(c.get(t, v, "big").isNull);
  auto s = c.stats(t);
  assert(s.entries == 2 && s.bytes == 8 && s.hits == 2 && s.misses == 3 && s.hitPercent == 40);
  assert(c.purgeTenant(t) == 2 && c.stats(t).entries == 0 && c.stats(TenantId("u")).hits == 0);
}
