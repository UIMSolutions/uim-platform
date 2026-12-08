/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Eviction (maxmemory): which keys make room for a write when the memory
/// of an instance would be exceeded, by its maxmemory policy.
///
///   noeviction       the write fails ("OOM command not allowed")
///   allkeys-lru      least recently used keys first
///   volatile-lru     like allkeys-lru, keys with a TTL only
///   allkeys-lfu      least frequently used (fewest hits) first
///   volatile-lfu     like allkeys-lfu, keys with a TTL only
///   allkeys-random   any keys (deterministic here: oldest first)
///   volatile-random  keys with a TTL (oldest first)
///   volatile-ttl     keys with a TTL, the shortest remaining TTL first
///
/// The written key itself is never evicted. If the candidates do not free
/// enough memory the write fails as well.
module uim.platform.redis.domain.services.eviction;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

/// Only keys with a TTL are candidates.
bool volatileOnly(MaxMemoryPolicy p) pure {
  return p == MaxMemoryPolicy.volatileLru || p == MaxMemoryPolicy.volatileLfu || p == MaxMemoryPolicy.volatileRandom
    || p == MaxMemoryPolicy.volatileTtl;
}

/// The keys to evict so that `needed` more bytes fit into `limit`, given the
/// current entries (without the written key). Throws ruleViolation
/// "rule.outOfMemory" if the policy forbids eviction or the candidates do
/// not free enough memory.
CacheEntry[] selectEvictions(const CacheEntry[] entries, long needed, long limit, MaxMemoryPolicy policy,
  string writtenKey, string instance) {
  long used;
  foreach (e; entries)
    used += e.sizeBytes;
  auto excess = used + needed - limit;
  if (excess <= 0)
    return null;
  if (needed > limit || policy == MaxMemoryPolicy.noeviction)
    throw RdsException.ruleViolation("rule.outOfMemory", instance, cast(string) policy);

  CacheEntry[] candidates;
  foreach (e; entries)
    if (e.key != writtenKey && (!volatileOnly(policy) || e.isVolatile))
      candidates ~= cast(CacheEntry) e;

  bool older(const CacheEntry a, const CacheEntry b) {
    return a.createdAt != b.createdAt ? a.createdAt < b.createdAt : a.key < b.key;
  }

  long lastUse(const CacheEntry e) {
    return e.lastAccessedAt > 0 ? e.lastAccessedAt : e.createdAt;
  }

  final switch (policy) {
  case MaxMemoryPolicy.noeviction:
    assert(false);
  case MaxMemoryPolicy.allkeysLru:
  case MaxMemoryPolicy.volatileLru:
    candidates.sort!((a, b) => lastUse(a) != lastUse(b) ? lastUse(a) < lastUse(b) : older(a, b));
    break;
  case MaxMemoryPolicy.allkeysLfu:
  case MaxMemoryPolicy.volatileLfu:
    candidates.sort!((a, b) => a.hits != b.hits ? a.hits < b.hits : older(a, b));
    break;
  case MaxMemoryPolicy.allkeysRandom:
  case MaxMemoryPolicy.volatileRandom:
    candidates.sort!((a, b) => older(a, b));
    break;
  case MaxMemoryPolicy.volatileTtl:
    candidates.sort!((a, b) => a.expiresAt != b.expiresAt ? a.expiresAt < b.expiresAt : older(a, b));
    break;
  }

  CacheEntry[] evicted;
  long freed;
  foreach (c; candidates) {
    if (freed >= excess)
      break;
    evicted ~= c;
    freed += c.sizeBytes;
  }
  if (freed < excess)
    throw RdsException.ruleViolation("rule.outOfMemory", instance, cast(string) policy);
  return evicted;
}

///
unittest {
  CacheEntry entry(string key, long created, long accessed, long hits, long expires = 0) {
    CacheEntry e;
    e.key = key;
    e.value = "x".replicate(36); // 1 + 36 + 64 ≈ 100 bytes
    e.createdAt = created;
    e.lastAccessedAt = accessed;
    e.hits = hits;
    e.expiresAt = expires;
    return e;
  }

  auto entries = [entry("a", 1, 50, 9), entry("b", 2, 10, 1, 900), entry("c", 3, 30, 5, 500)];
  auto size = entries[0].sizeBytes;
  assert(size == 101);
  // fits: nothing to evict
  assert(selectEvictions(entries, 50, 1000, MaxMemoryPolicy.noeviction, "d", "i").length == 0);
  // one key too many
  assert(failsWith(RdsErrorKind.ruleViolation, () {
      selectEvictions(entries, size, 3 * size, MaxMemoryPolicy.noeviction, "d", "i");
    }));
  assert(selectEvictions(entries, size, 3 * size, MaxMemoryPolicy.allkeysLru, "d", "i")[0].key == "b");
  assert(selectEvictions(entries, size, 3 * size, MaxMemoryPolicy.allkeysLfu, "d", "i")[0].key == "b");
  assert(selectEvictions(entries, size, 3 * size, MaxMemoryPolicy.allkeysRandom, "d", "i")[0].key == "a");
  assert(selectEvictions(entries, size, 3 * size, MaxMemoryPolicy.volatileTtl, "d", "i")[0].key == "c");
  assert(selectEvictions(entries, size, 3 * size, MaxMemoryPolicy.volatileLfu, "d", "i")[0].key == "b");
  // two keys needed
  auto two = selectEvictions(entries, 2 * size, 3 * size, MaxMemoryPolicy.allkeysLru, "d", "i");
  assert(two.length == 2 && two[0].key == "b" && two[1].key == "c");
  // volatile policies: only b and c are candidates — not enough for three keys
  assert(failsWith(RdsErrorKind.ruleViolation, () {
      selectEvictions(entries, 3 * size, 3 * size, MaxMemoryPolicy.volatileLru, "d", "i");
    }));
  // the written key is no candidate
  assert(selectEvictions(entries, size, 3 * size, MaxMemoryPolicy.allkeysLru, "b", "i")[0].key == "c");
  // larger than the instance
  assert(failsWith(RdsErrorKind.ruleViolation, () {
      selectEvictions(entries, 5000, 1000, MaxMemoryPolicy.allkeysLru, "d", "i");
    }));
}
