/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The composition model: data providers, data products, unification rules,
/// source configurations and attribute mappings. Changes need Configure.
module uim.platform.datasphere_composer.application.usecases.catalog;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Shared wiring of the maintained resources of the composition model.
abstract class CatalogInteractor(TEntity, TId, TInput) : ResourceInteractor!(TEntity, TId, TInput) {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override string writeScope() {
    return configureScope;
  }

  protected override TInput toInput(const TEntity e) {
    return inputOf!TInput(e);
  }

  protected override void fromInput(TenantId t, ref TEntity e, TInput i, bool creating, const Caller caller) {
    assignInput(e, i);
  }

  protected DataProduct productOf(TenantId t, string id) {
    requireText(id, "dataProductId");
    return repos.products.findById(t, DataProductId(id)).required("product", id);
  }
}

class ManageProvidersUseCase : CatalogInteractor!(DataProvider, DataProviderId, ProviderInput), IManageProviders {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IComposerRepository!(DataProvider, DataProviderId) store() {
    return repos.providers;
  }

  protected override string term() {
    return "provider";
  }

  protected override string eventPrefix() {
    return "provider";
  }

  protected override void beforeSave(TenantId t, ref DataProvider e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.providers.findAll(t), e, "provider");
  }

  protected override Json beforeRemove(TenantId t, const DataProvider e, const Caller caller) {
    auto products = repos.products.countByReference(t, "providerId", e.id.value);
    if (products > 0)
      throw ComposerException.ruleViolation("rule.providerInUse", e.name, products.to!string);
    return Json.emptyObject;
  }
}

class ManageProductsUseCase : CatalogInteractor!(DataProduct, DataProductId, ProductInput), IManageProducts {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IComposerRepository!(DataProduct, DataProductId) store() {
    return repos.products;
  }

  protected override string term() {
    return "product";
  }

  protected override string eventPrefix() {
    return "product";
  }

  protected override string[] immutableAttributes() {
    return ["providerId"];
  }

  protected override void fromInput(TenantId t, ref DataProduct e, ProductInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    if (e.schemaVersion.length == 0)
      e.schemaVersion = "1.0.0";
    requireText(e.providerId.value, "providerId");
    repos.providers.findById(t, e.providerId).required("provider", e.providerId.value);
  }

  protected override void beforeSave(TenantId t, ref DataProduct e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.products.findByReference(t, "providerId", e.providerId.value), e, "product");
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.dataProducts, repos.products.countAll(t)))
        throw ComposerException.ruleViolation("rule.quotaDataProducts", t.value, q.dataProducts.to!string);
    }
  }

  /// The source configuration, its mappings and the records go with the data product.
  protected override Json beforeRemove(TenantId t, const DataProduct e, const Caller caller) {
    size_t mappings;
    auto configs = repos.configs.findByReference(t, "dataProductId", e.id.value);
    foreach (c; configs) {
      mappings += repos.mappings.removeByReference(t, "configId", c.id.value);
      repos.configs.removeById(t, c.id);
    }
    auto records = repos.records.removeByReference(t, "dataProductId", e.id.value);
    return Json(["configs": Json(configs.length), "mappings": Json(mappings), "records": Json(records)]);
  }
}

class ManageRulesUseCase : CatalogInteractor!(UnificationRule, UnificationRuleId, RuleInput), IManageRules {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IComposerRepository!(UnificationRule, UnificationRuleId) store() {
    return repos.rules;
  }

  protected override string term() {
    return "rule";
  }

  protected override string eventPrefix() {
    return "rule";
  }

  protected override void beforeSave(TenantId t, ref UnificationRule e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.rules.findAll(t), e, "rule");
  }
}

class ManageConfigsUseCase : CatalogInteractor!(DataSourceConfig, DataSourceConfigId, ConfigInput), IManageConfigs {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IComposerRepository!(DataSourceConfig, DataSourceConfigId) store() {
    return repos.configs;
  }

  protected override string term() {
    return "config";
  }

  protected override string eventPrefix() {
    return "config";
  }

  protected override string[] immutableAttributes() {
    return ["dataProductId"];
  }

  /// The provider follows from the data product; the name defaults to the product's.
  protected override void fromInput(TenantId t, ref DataSourceConfig e, ConfigInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    auto product = productOf(t, e.dataProductId.value);
    e.providerId = product.providerId;
    if (e.name.length == 0)
      e.name = product.name;
  }

  protected override void beforeSave(TenantId t, ref DataSourceConfig e, bool creating, const string[] changed, const Caller caller) {
    foreach (o; repos.configs.findByReference(t, "dataProductId", e.dataProductId.value))
      if (o.id != e.id)
        throw ComposerException.conflict("rule.configExists", productOf(t, e.dataProductId.value).name, o.name);
  }

  protected override Json beforeRemove(TenantId t, const DataSourceConfig e, const Caller caller) {
    return Json(["mappings": Json(repos.mappings.removeByReference(t, "configId", e.id.value))]);
  }
}

class ManageMappingsUseCase : CatalogInteractor!(AttributeMapping, AttributeMappingId, MappingInput), IManageMappings {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IComposerRepository!(AttributeMapping, AttributeMappingId) store() {
    return repos.mappings;
  }

  protected override string term() {
    return "mapping";
  }

  protected override string eventPrefix() {
    return "mapping";
  }

  protected override string[] immutableAttributes() {
    return ["configId"];
  }

  protected override void fromInput(TenantId t, ref AttributeMapping e, MappingInput i, bool creating, const Caller caller) {
    assignInput!(["delimiter"])(e, i);
    e.delimiter = i.delimiter; // blanks are the point of a delimiter: not trimmed
    requireText(e.configId.value, "configId");
    repos.configs.findById(t, e.configId).required("config", e.configId.value);
    if (creating && e.sortOrder == 0)
      e.sortOrder = cast(int) repos.mappings.countByReference(t, "configId", e.configId.value) * 10 + 10;
  }

  protected override void beforeSave(TenantId t, ref AttributeMapping e, bool creating, const string[] changed, const Caller caller) {
    foreach (o; repos.mappings.findByReference(t, "configId", e.configId.value))
      if (o.id != e.id && sameName(o.sourceAttributeName, e.sourceAttributeName) && o.targetAttributeName == e.targetAttributeName)
        throw ComposerException.conflict("rule.mappingExists", e.name);
  }
}
