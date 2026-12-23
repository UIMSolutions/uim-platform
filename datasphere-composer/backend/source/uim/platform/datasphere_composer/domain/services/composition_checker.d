/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The composition check (pure): which data products take part in a run and
/// what is wrong with the configuration. Errors prevent a run, warnings
/// exclude a data product or weaken a rule.
///
///   noProducts             no data product can take part                 error
///   noRules                no active unification rule                    error
///   unknownProduct         a selected data product does not exist        error
///   productInactive        disabled or not active                        warning
///   providerInactive       its provider is missing or not active         warning
///   productWithoutConfig   no source configuration                       warning
///   configDisabled         the source configuration is disabled          warning
///   configWithoutMappings  no active attribute mapping                   warning
///   emptyProduct           no records ingested                           warning
///   ruleAttributeUnmapped  no included source supplies an identifier     warning
///   unknownRule            an identifier mapping names an unknown rule   warning
module uim.platform.datasphere_composer.domain.services.composition_checker;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// A snapshot of the configuration of a tenant.
struct CompositionInput {
  DataProvider[] providers;
  DataProduct[] products;
  DataSourceConfig[] configs;
  AttributeMapping[] mappings;
  UnificationRule[] rules;
  string[] selectedProductIds; /// empty = every enabled data product
  size_t[string] recordCounts; /// data product id → ingested records
}

/// What takes part in a run.
struct CompositionPlan {
  Finding[] findings;
  DataProduct[] products; /// included, in creation order
  DataSourceConfig[string] configOf; /// data product id → configuration
  AttributeMapping[][string] mappingsOf; /// configuration id → active mappings by sortOrder
  UnificationRule[] rules; /// active, by priority

  bool runnable() const {
    return countOf(findings, FindingSeverity.error) == 0;
  }
}

CompositionPlan planComposition(const CompositionInput input) @trusted {
  CompositionPlan plan;
  void finding(FindingSeverity s, string code, string type, string id, string[] args...) {
    plan.findings ~= Finding(s, code, type, id, args.dup);
  }

  DataProvider[string] providers;
  foreach (p; input.providers)
    providers[p.id.value] = cast(DataProvider) p;
  DataSourceConfig[string] configs;
  foreach (c; input.configs)
    configs[c.dataProductId.value] = cast(DataSourceConfig) c;
  AttributeMapping[][string] mappings;
  foreach (m; input.mappings)
    if (m.active)
      mappings[m.configId.value] ~= cast(AttributeMapping) m;
  foreach (key, ref list; mappings)
    list.sort!((a, b) => a.sortOrder != b.sortOrder ? a.sortOrder < b.sortOrder : a.createdAt < b.createdAt);

  DataProduct[] candidates;
  if (input.selectedProductIds.length) {
    foreach (id; input.selectedProductIds) {
      auto found = input.products.filter!(p => p.id.value == id).array;
      if (found.length == 0)
        finding(FindingSeverity.error, "unknownProduct", "product", id, id);
      else
        candidates ~= cast(DataProduct) found[0];
    }
  } else
    candidates = input.products.filter!(p => p.enabled).map!(p => cast(DataProduct) p).array;

  foreach (p; candidates) {
    auto id = p.id.value;
    if (!p.feedsComposition) {
      finding(FindingSeverity.warning, "productInactive", "product", id, p.name);
      continue;
    }
    auto provider = p.providerId.value in providers;
    if (provider is null || !provider.isActive) {
      finding(FindingSeverity.warning, "providerInactive", "product", id, p.name,
        provider is null ? p.providerId.value : provider.name);
      continue;
    }
    auto config = id in configs;
    if (config is null) {
      finding(FindingSeverity.warning, "productWithoutConfig", "product", id, p.name);
      continue;
    }
    if (!config.enabled) {
      finding(FindingSeverity.warning, "configDisabled", "config", config.id.value, config.name, p.name);
      continue;
    }
    auto active = mappings.get(config.id.value, null);
    if (active.length == 0 && config.identifiers.length == 0) {
      finding(FindingSeverity.warning, "configWithoutMappings", "config", config.id.value, config.name);
      continue;
    }
    if (input.recordCounts.get(id, 0) == 0)
      finding(FindingSeverity.warning, "emptyProduct", "product", id, p.name);
    plan.products ~= p;
    plan.configOf[id] = *config;
    plan.mappingsOf[config.id.value] = active;
  }
  if (plan.products.length == 0)
    finding(FindingSeverity.error, "noProducts", "product", "");

  plan.rules = input.rules.filter!(r => r.active).map!(r => cast(UnificationRule) r).array;
  plan.rules.sort!((a, b) => a.priority != b.priority ? a.priority < b.priority : a.createdAt < b.createdAt);
  if (plan.rules.length == 0)
    finding(FindingSeverity.error, "noRules", "rule", "");

  // which profile attributes the included sources supply
  bool[string] supplied;
  foreach (p; plan.products) {
    auto c = plan.configOf[p.id.value];
    foreach (m; plan.mappingsOf.get(c.id.value, null))
      supplied[m.targetAttributeName] = true;
    foreach (im; c.identifiers)
      supplied[im.ruleAttributeName] = true;
    if (input.recordCounts.get(p.id.value, 0) > 0)
      supplied["externalId"] = true; // the key of the source record
  }
  foreach (r; plan.rules)
    foreach (a; r.identifierAttributes)
      if (plan.products.length && a !in supplied)
        finding(FindingSeverity.warning, "ruleAttributeUnmapped", "rule", r.id.value, r.name, a);
  foreach (p; plan.products) {
    auto c = plan.configOf[p.id.value];
    foreach (im; c.identifiers)
      if (im.ruleId.length && !input.rules.any!(r => r.id.value == im.ruleId))
        finding(FindingSeverity.warning, "unknownRule", "config", c.id.value, c.name, im.ruleId);
  }
  plan.findings.sort!((a, b) => a.severity != b.severity ? a.severity == FindingSeverity.error : false);
  return plan;
}

version (unittest) {
  /// A small, valid configuration (tests).
  CompositionInput sampleCompositionInput() {
    CompositionInput i;
    DataProvider s4;
    s4.id = DataProviderId("s4");
    s4.name = "S/4HANA";
    i.providers = [s4];
    DataProduct bp;
    bp.id = DataProductId("bp");
    bp.providerId = s4.id;
    bp.name = "Business Partners";
    i.products = [bp];
    DataSourceConfig c;
    c.id = DataSourceConfigId("c1");
    c.name = "BP";
    c.dataProductId = bp.id;
    c.qualityRank = QualityRank.high;
    i.configs = [c];
    AttributeMapping m;
    m.id = AttributeMappingId("m1");
    m.configId = c.id;
    m.sourceAttributeName = "Mail";
    m.targetAttributeName = "email";
    i.mappings = [m];
    UnificationRule r;
    r.id = UnificationRuleId("r1");
    r.name = "E-mail";
    r.identifierAttributes = ["email"];
    i.rules = [r];
    i.recordCounts["bp"] = 2;
    return i;
  }
}

///
unittest {
  auto input = sampleCompositionInput();
  auto plan = planComposition(input);
  assert(plan.runnable && plan.products.length == 1 && plan.findings.length == 0, plan.findings.to!string);
  input.rules[0].identifierAttributes = ["phone"];
  assert(planComposition(input).findings.map!(f => f.code).array == ["ruleAttributeUnmapped"]);
  input.rules[0].active = false;
  auto failed = planComposition(input);
  assert(!failed.runnable && failed.findings[0].code == "noRules");
  input = sampleCompositionInput();
  input.providers[0].status = ProviderStatus.inactive;
  auto codes = planComposition(input).findings.map!(f => f.code).array;
  assert(codes.canFind("providerInactive") && codes.canFind("noProducts") && codes[0] == "noProducts", codes.to!string);
  input = sampleCompositionInput();
  input.selectedProductIds = ["nope"];
  assert(planComposition(input).findings[0].code == "unknownProduct");
}
