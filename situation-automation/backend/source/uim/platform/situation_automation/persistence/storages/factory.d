/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Selects the document store implementation.
///   memory             in-process, lost on exit (tests, ephemeral demos)
///   file               one JSON snapshot shared by server, CLI and GUI (development, single node)
///   sqlite | database  one SQLite database file (single node, transactions, larger data)
///   mongodb            a MongoDB database (several replicas, Kubernetes, BTP)
module uim.platform.situation_automation.persistence.storages.factory;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

enum string[] storageKinds = ["memory", "file", "sqlite", "database", "mongodb"];

/// A document store that is also the unit of work for batched writes.
struct StorageSetup {
  IDocumentStore store;
  ISituationAutomationUnitOfWork unitOfWork;
  string kind;
  string location; /// file, database or MongoDB database name (diagnostics)
}

/// Where the data lives.
struct StorageOptions {
  string kind = "memory";
  string dataFile = "data/situation-automation.json";
  string databaseFile = "data/situation-automation.db";
  string mongoUri = "mongodb://127.0.0.1:27017";
  string mongoDatabase = "uim_situation_automation";
}

StorageSetup createStorage(StorageOptions o) {
  switch (o.kind.strip.toLower) {
  case "memory":
    auto m = new BatchingMemoryDocumentStore;
    return StorageSetup(m, m, "memory", "");
  case "file":
    if (o.dataFile.strip.length == 0)
      throw new Exception("storage 'file' needs a dataFile");
    auto f = new BatchingFileDocumentStore(o.dataFile);
    return StorageSetup(f, f, "file", o.dataFile);
  case "sqlite":
  case "database":
    if (o.databaseFile.strip.length == 0)
      throw new Exception("storage 'sqlite' needs a databaseFile");
    auto s = new SqliteDocumentStore(o.databaseFile);
    return StorageSetup(s, s, "sqlite", o.databaseFile);
  case "mongodb":
    if (o.mongoUri.strip.length == 0)
      throw new Exception("storage 'mongodb' needs a mongoUri");
    auto g = new MongoDocumentStore(o.mongoUri, o.mongoDatabase);
    return StorageSetup(g, g, "mongodb", o.mongoDatabase);
  default:
    throw new Exception("Unknown storage '" ~ o.kind ~ "' (allowed: " ~ storageKinds.join(", ") ~ ")");
  }
}

///
unittest {
  auto m = createStorage(StorageOptions("memory"));
  assert(m.kind == "memory" && m.store !is null && m.unitOfWork !is null);
  auto s = createStorage(StorageOptions("database", "", ":memory:"));
  assert(s.kind == "sqlite");
  bool failed;
  try
    createStorage(StorageOptions("cassandra"));
  catch (Exception)
    failed = true;
  assert(failed);
}
