/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port of the content cache: the bytes of recently served files,
/// addressed by tenant, version and path. Released versions are immutable, so
/// entries never go stale; deleting applications or hosts purges the tenant.
module uim.platform.html_repository.ports.storages.content_cache;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct CachedContent {
  AppFileId fileId;
  string path;
  string contentType;
  string etag;
  immutable(ubyte)[] content;

  bool isNull() const {
    return fileId.isNull;
  }
}

struct ContentCacheStats {
  long entries;
  long bytes;
  long hits;
  long misses;
  long capacityBytes;

  long hitPercent() const {
    auto total = hits + misses;
    return total > 0 ? hits * 100 / total : 0;
  }
}

interface IContentCache {
  /// The cached content (isNull if there is none); counts a hit or a miss.
  CachedContent get(TenantId t, AppVersionId versionId, string path);
  /// Keep the content (entries larger than the entry limit are not kept).
  void put(TenantId t, AppVersionId versionId, CachedContent content);
  /// Remove the entries of a tenant; returns the count.
  size_t purgeTenant(TenantId t);
  /// Usage of a tenant.
  ContentCacheStats stats(TenantId t);
}

/// Caches nothing (tests, cache disabled).
class NullContentCache : IContentCache {
  CachedContent get(TenantId t, AppVersionId versionId, string path) {
    return CachedContent.init;
  }

  void put(TenantId t, AppVersionId versionId, CachedContent content) {
  }

  size_t purgeTenant(TenantId t) {
    return 0;
  }

  ContentCacheStats stats(TenantId t) {
    return ContentCacheStats.init;
  }
}
