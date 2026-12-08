/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A key of an instance with its value, data type and time to live. The
/// value is text: plain for strings, a JSON array (list, set, stream) or a
/// JSON object (hash, zset: member → score) for the structured types. An
/// expired key is gone (lazy expiry like Redis, plus the housekeeping).
module uim.platform.redis.domain.entities.cache_entry;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

/// Largest value the service accepts (1 MiB).
enum size_t maxValueBytes = 1024 * 1024;
/// Bookkeeping bytes Redis spends per key (dictionary entry, object header).
enum long keyOverheadBytes = 64;

struct CacheEntry {
  mixin TenantEntity!CacheEntryId;

  ServiceInstanceId instanceId;
  string key; /// unique per instance
  CacheEntryType entryType = CacheEntryType.string_;
  string value;
  long ttlSeconds; /// 0 = persistent
  long expiresAt; /// from the ttl (std time), 0 = never
  long hits; /// lookups that found the key
  long lastAccessedAt;

  /// Memory of the key (key, value and the per-key overhead).
  long sizeBytes() const {
    return cast(long)(key.length + value.length) + keyOverheadBytes;
  }

  bool isVolatile() const {
    return expiresAt > 0;
  }

  bool isExpiredAt(long now) const {
    return expiresAt > 0 && expiresAt <= now;
  }

  /// Remaining seconds to live (-1 = persistent, 0 = expired).
  long remainingSecondsAt(long now) const {
    if (expiresAt <= 0)
      return -1;
    return expiresAt <= now ? 0 : (expiresAt - now + hnsecsPerSecondL - 1) / hnsecsPerSecondL;
  }

  void validate() const {
    requireId(id.value, "entryId");
    if (instanceId.isNull)
      throw RdsException.invalid("error.required", "@field.instanceId");
    requireCacheKey(key);
    if (value.length > maxValueBytes)
      throw RdsException.invalid("error.valueTooLarge", maxValueBytes.to!string);
    requireRange(ttlSeconds, 0, 365L * 86_400, "ttlSeconds");
    requireValueShape(entryType, value);
  }
}

/// The value fits the data type: structured types are JSON (array or object).
void requireValueShape(CacheEntryType type, string value) @trusted {
  final switch (type) {
  case CacheEntryType.string_:
    return;
  case CacheEntryType.list:
  case CacheEntryType.set:
  case CacheEntryType.stream:
  case CacheEntryType.hash:
  case CacheEntryType.zset:
    auto wantsObject = type == CacheEntryType.hash || type == CacheEntryType.zset;
    Json j;
    try
      j = parseJsonString(value.strip.length ? value : (wantsObject ? "{}" : "[]"));
    catch (Exception)
      throw RdsException.invalid("error.valueShape", cast(string) type);
    if (wantsObject ? j.type != Json.Type.object : j.type != Json.Type.array)
      throw RdsException.invalid("error.valueShape", cast(string) type);
    if (type == CacheEntryType.zset)
      foreach (string member, score; j)
        if (score.type != Json.Type.int_ && score.type != Json.Type.float_)
          throw RdsException.invalid("error.valueShape", cast(string) type);
    if (type == CacheEntryType.set) {
      bool[string] seen;
      foreach (item; j)
        if ((item.toString in seen) !is null)
          throw RdsException.invalid("error.setDuplicates");
        else
          seen[item.toString] = true;
    }
  }
}

///
unittest {
  CacheEntry e;
  e.id = CacheEntryId("e1");
  e.instanceId = ServiceInstanceId("i1");
  e.key = "session:1";
  e.value = "abc";
  e.validate();
  assert(e.sizeBytes == 9 + 3 + keyOverheadBytes && !e.isVolatile && e.remainingSecondsAt(0) == -1);
  e.expiresAt = plusSeconds(1000, 10);
  assert(e.remainingSecondsAt(1000) == 10 && e.isExpiredAt(plusSeconds(1000, 10)));
  e.entryType = CacheEntryType.hash;
  assert(failsWith(RdsErrorKind.invalid, () { e.validate(); }));
  e.value = `{"name":"Ada"}`;
  e.validate();
  e.entryType = CacheEntryType.zset;
  assert(failsWith(RdsErrorKind.invalid, () { e.validate(); }), "zset scores are numbers");
  e.value = `{"ada":1,"bob":2.5}`;
  e.validate();
  e.entryType = CacheEntryType.set;
  e.value = `["a","a"]`;
  assert(failsWith(RdsErrorKind.invalid, () { e.validate(); }));
  e.entryType = CacheEntryType.list;
  e.value = `["a","a"]`;
  e.validate();
  e.value = "";
  e.validate();
}
