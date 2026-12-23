/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Source records of data products: maintained one by one or ingested in
/// bulk (Configure).
module uim.platform.datasphere_composer.application.usecases.records;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Most records of one ingestion.
enum size_t maxIngestRecords = 10_000;

class ManageRecordsUseCase : ResourceInteractor!(SourceRecord, SourceRecordId, RecordInput), IManageRecords {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IComposerRepository!(SourceRecord, SourceRecordId) store() {
    return repos.records;
  }

  protected override string term() {
    return "record";
  }

  protected override string eventPrefix() {
    return "record";
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override string[] immutableAttributes() {
    return ["dataProductId"];
  }

  protected override RecordInput toInput(const SourceRecord e) {
    return inputOf!RecordInput(e);
  }

  protected override void fromInput(TenantId t, ref SourceRecord e, RecordInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    requireText(e.dataProductId.value, "dataProductId");
    repos.products.findById(t, e.dataProductId).required("product", e.dataProductId.value);
  }

  protected override Json auditData(const SourceRecord e) {
    return Json(["dataProductId": Json(e.dataProductId.value), "name": Json(e.externalId.length ? e.externalId : e.id.value)]);
  }

  IngestResult ingest(IngestRequest r) @trusted {
    r.caller.require(configureScope);
    requireText(r.dataProductId, "dataProductId");
    auto product = repos.products.findById(r.tenantId, DataProductId(r.dataProductId)).required("product", r.dataProductId);
    if (jsonDepth(r.records) > maxJsonDepth)
      throw ComposerException.invalid("error.jsonDepth", "@field.records", maxJsonDepth.to!string);
    Json items;
    try
      items = parseJsonString(r.records.strip.length ? r.records : "[]");
    catch (Exception)
      throw ComposerException.invalid("error.recordsArray");
    if (items.type != Json.Type.array)
      throw ComposerException.invalid("error.recordsArray");
    if (items.length > maxIngestRecords)
      throw ComposerException.invalid("error.ingestLimit", maxIngestRecords.to!string);
    auto keyName = r.externalIdAttribute.strip.length ? r.externalIdAttribute.strip : "externalId";
    // a record whose external id is known in the data product is replaced (it keeps its id)
    SourceRecord[string] known;
    foreach (e; repos.records.findByReference(r.tenantId, "dataProductId", product.id.value))
      if (e.externalId.length)
        known[e.externalId] = e;
    SourceRecord[] records;
    size_t[string] position; // external id → index in records (the last one of a call wins)
    foreach (item; items.get!(Json[])) {
      if (!item.isObject)
        throw ComposerException.invalid("error.recordsArray");
      string externalId;
      if (keyName in item)
        externalId = item[keyName].type == Json.Type.string ? item[keyName].get!string : item[keyName].toString;
      SourceRecord e;
      if (auto existing = externalId in known) {
        e = *existing;
        stampUpdated(e, r.caller.user, nextTime);
      } else {
        stampCreated!(SourceRecord, SourceRecordId)(e, r.tenantId, r.caller.user, newResourceId(), nextTime);
        e.dataProductId = product.id;
        e.externalId = externalId;
      }
      e.attributes = item.toString;
      e.validate();
      if (externalId.length) {
        if (auto at = externalId in position) {
          e.id = records[*at].id;
          records[*at] = e;
          continue;
        }
        position[externalId] = records.length;
        known[externalId] = e;
      }
      records ~= e;
    }
    batch(() {
      foreach (e; records)
        repos.records.save(e);
    });
    if (records.length)
      emit("record.ingested", r.tenantId, r.caller.user, product.id.value, Json([
          "name": Json(product.name), "dataProductId": Json(product.id.value), "records": Json(records.length)
        ]));
    return IngestResult(records.length);
  }

  size_t[string] countsByProduct(TenantId t) {
    return repos.records.countsByProduct(t);
  }
}
