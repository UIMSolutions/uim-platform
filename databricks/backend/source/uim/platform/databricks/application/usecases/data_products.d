/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// SAP Business Data Cloud data products (Manage; synchronizing: Operate).
/// A data product is mounted into its target catalog / schema; a sync needs
/// a running workspace and makes it available.
module uim.platform.databricks.application.usecases.data_products;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageDataProductsUseCase : WorkspaceResourceInteractor!(DataProduct, DataProductId, DataProductInput),
IManageDataProducts {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(DataProduct, DataProductId) store() {
    return repos.dataProducts;
  }

  protected override string term() {
    return "dataProduct";
  }

  protected override string eventPrefix() {
    return "dataProduct";
  }

  protected override DataProductInput toInput(const DataProduct e) {
    return DataProductInput(e.workspaceId.value, e.name, e.description, e.provider, e.sourceSystem, e.version_,
      cast(string) e.status, cast(string) e.shareMode, e.targetCatalog, e.targetSchema, e.tags.dup);
  }

  protected override void fromInput(TenantId t, ref DataProduct e, DataProductInput i, bool creating, const Caller caller) {
    e.workspaceId = workspaceOf(t, i.workspaceId).id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.provider = i.provider.strip;
    e.sourceSystem = i.sourceSystem.strip;
    e.version_ = i.version_.strip;
    e.status = parseDomainEnumOr!DataProductStatus(i.status, DataProductStatus.pending, "status");
    e.shareMode = parseDomainEnumOr!ShareMode(i.shareMode, ShareMode.readOnly, "shareMode");
    e.targetCatalog = i.targetCatalog.strip.length ? i.targetCatalog.strip : "sap_bdc";
    e.targetSchema = i.targetSchema.strip.length ? i.targetSchema.strip : e.id.value.replace("-", "_").replace(".", "_");
    e.tags = cleanList(i.tags);
  }

  protected override void authorizeWrite(TenantId t, const DataProduct e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override void beforeSave(TenantId t, ref DataProduct e, bool creating, const string[] changed,
    const Caller caller) {
    auto name = e.name;
    if (taken(t, e, (const DataProduct o) => o.name == name))
      throw DbxException.ruleViolation("rule.nameExists", "@term.dataProduct", e.name, e.workspaceId.value);
  }

  DataProduct sync(TenantId t, DataProductId id, const Caller caller) {
    caller.require(operateScope);
    auto d = get(t, id, caller);
    requireRunning(workspaceOf(t, d.workspaceId.value));
    d.status = DataProductStatus.available;
    d.lastSyncAt = now;
    d.syncCount++;
    stampUpdated(d, caller.user, now);
    repos.dataProducts.save(d);
    emit("dataProduct.synced", t, caller.user, d.id.value, Json([
        "target": Json(d.targetCatalog ~ "." ~ d.targetSchema), "version": Json(d.version_)
      ]));
    return d;
  }
}
