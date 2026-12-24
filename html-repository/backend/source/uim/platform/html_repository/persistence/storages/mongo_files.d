/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file content store in MongoDB (fileStore "mongodb"; "auto" picks it for
/// storage "mongodb"): every instance of the service sees the same contents and
/// they survive a restart — on Cloud Foundry the local disk does neither.
///
///   hr.contents        { _id: "<tenant>/<key>", tenant, generation, chunks, size }
///   hr.contentChunks   { _id: "<tenant>/<key>/<generation>/<n>", tenant, data }
///
/// A content is split into chunks (a MongoDB document holds at most 16 MB).
/// Each write stores its chunks under a new generation and then switches the
/// head from the generation it saw (compare and swap), so readers see the old
/// or the new content, never a mixture; the old chunks go afterwards.
module uim.platform.html_repository.persistence.storages.mongo_files;

import vibe.db.mongo.mongo : connectMongoDB;
import vibe.db.mongo.client : MongoClient;
import vibe.db.mongo.database : MongoDatabase;
import vibe.db.mongo.collection : MongoCollection;
import vibe.data.bson : Bson, BsonBinData;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class MongoFileContentStore : IFileContentStore {
  enum size_t chunkBytes = 1024 * 1024;
  private enum int maxAttempts = 5;

  protected MongoClient client;
  protected MongoDatabase database;
  protected string databaseName;
  protected bool indexed;

  this(string uri, string databaseName) @trusted {
    enforce(uri.strip.length > 0, "fileStore 'mongodb' needs a mongoUri");
    enforce(databaseName.length > 0, "fileStore 'mongodb' needs a mongoDatabase");
    this.databaseName = databaseName;
    client = connectMongoDB(uri);
    database = client.getDatabase(databaseName);
  }

  void write(TenantId t, string key, const(ubyte)[] data) @trusted {
    auto id = headId(t, key);
    ensureIndexes();
    auto generation = newResourceId();
    size_t chunks;
    bool stored;
    // no orphaned chunks if a chunk or the head cannot be written
    scope (exit)
      if (!stored)
        discardChunks(id, generation, chunks + 1);

    for (size_t at = 0; at < data.length; at += chunkBytes) {
      auto b = Bson.emptyObject;
      b["_id"] = Bson(chunkId(id, generation, chunks));
      b["tenant"] = Bson(t.value);
      b["data"] = Bson(BsonBinData(BsonBinData.Type.generic, data[at .. min(at + chunkBytes, data.length)].idup));
      parts.insertOne(b);
      chunks++;
    }

    auto head = Bson.emptyObject;
    head["_id"] = Bson(id);
    head["tenant"] = Bson(t.value);
    head["generation"] = Bson(generation);
    head["chunks"] = Bson(cast(long) chunks);
    head["size"] = Bson(cast(long) data.length);
    foreach (attempt; 0 .. maxAttempts) {
      auto old = heads.findOne(["_id": id]);
      if (old.isNull) {
        try {
          heads.insertOne(head);
          stored = true;
          return;
        } catch (Exception e) {
          // another writer was first: replace its content; any other error is final
          if (heads.findOne(["_id": id]).isNull)
            throw e;
          continue;
        }
      }
      auto previous = old["generation"].get!string;
      if (heads.replaceOne(["_id": id, "generation": previous], head).matchedCount > 0) {
        stored = true;
        removeChunks(id, previous, cast(size_t) old["chunks"].get!long);
        return;
      }
    }
    throw new Exception("The file content '" ~ id ~ "' is being changed by others");
  }

  ubyte[] read(TenantId t, string key) @trusted {
    auto id = headId(t, key);
    foreach (attempt; 0 .. maxAttempts) {
      auto head = heads.findOne(["_id": id]);
      if (head.isNull)
        return null;
      auto size = cast(size_t) head["size"].get!long;
      auto content = appender!(ubyte[]);
      content.reserve(size);
      foreach (n; 0 .. cast(size_t) head["chunks"].get!long) {
        auto part = parts.findOne(["_id": chunkId(id, head["generation"].get!string, n)]);
        if (part.isNull)
          break; // replaced meanwhile: read the new generation
        content ~= part["data"].get!BsonBinData.rawData;
      }
      if (content.data.length == size)
        return content.data;
    }
    throw new Exception("The file content '" ~ id ~ "' is incomplete");
  }

  bool exists(TenantId t, string key) @trusted {
    return !heads.findOne(["_id": headId(t, key)]).isNull;
  }

  bool remove(TenantId t, string key) @trusted {
    auto id = headId(t, key);
    foreach (attempt; 0 .. maxAttempts) {
      auto head = heads.findOne(["_id": id]);
      if (head.isNull)
        return false;
      auto generation = head["generation"].get!string;
      if (heads.deleteOne(["_id": id, "generation": generation]).deletedCount > 0) {
        removeChunks(id, generation, cast(size_t) head["chunks"].get!long);
        return true;
      }
    }
    return false;
  }

  size_t purgeTenant(TenantId t) @trusted {
    requireId(t.value, "tenant");
    auto n = cast(size_t) heads.deleteMany(["tenant": t.value]).deletedCount;
    parts.deleteMany(["tenant": t.value]);
    return n;
  }

  string location() {
    return "mongodb:" ~ databaseName;
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  protected MongoCollection heads() @trusted {
    return database["hr.contents"];
  }

  protected MongoCollection parts() @trusted {
    return database["hr.contentChunks"];
  }

  protected static string headId(TenantId t, string key) {
    requireId(t.value, "tenant");
    requireId(key, "id");
    return t.value ~ "/" ~ key;
  }

  protected static string chunkId(string id, string generation, size_t n) {
    return id ~ "/" ~ generation ~ "/" ~ n.to!string;
  }

  protected void removeChunks(string id, string generation, size_t count) @trusted {
    foreach (n; 0 .. count)
      parts.deleteOne(["_id": chunkId(id, generation, n)]);
  }

  /// Best effort clean-up of a failed write (its error is the one to report).
  protected void discardChunks(string id, string generation, size_t count) nothrow {
    try
      removeChunks(id, generation, count);
    catch (Exception) {
    }
  }

  /// The tenant index only speeds up offboarding: never a reason to fail.
  protected void ensureIndexes() @trusted {
    import vibe.db.mongo.collection : IndexModel;

    if (indexed)
      return;
    indexed = true;
    try {
      IndexModel model;
      model.keys = Bson(["tenant": Bson(1)]);
      heads.createIndex(model);
      parts.createIndex(model);
    } catch (Exception) {
    }
  }
}
