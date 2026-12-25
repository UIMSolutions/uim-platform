/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.usecases.manage.metadata_objects;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageMetadataObjectsUseCase : ResourceUseCase!MetadataObject, IManageMetadataObjects {
  protected IManageAppDefinitionsUseCase definitions;

  this(IEntityRepository!MetadataObject repo, IManageAppDefinitionsUseCase definitions) {
    super(repo);
    this.definitions = definitions;
  }

  protected override string label() {
    return "Metadata object";
  }

  protected override void prepare(ref MetadataObject next, const MetadataObject previous, UserId by, ref string[] errors) {
    errors ~= MetadataModel.validate(next);
    if (errors.length)
      return;
    requireDraft(next.tenantId, next.definitionId);
    if (!previous.isNull && previous.definitionId != next.definitionId)
      requireDraft(previous.tenantId, previous.definitionId);
    ensureUnique(elementsOf(next.tenantId, next.definitionId).any!(e => e.id != next.id && e.type == next.type
        && e.moduleName == next.moduleName && e.name == next.name),
      enumValue(next.type) ~ " '" ~ next.name ~ "' already exists in this definition");
  }

  protected override void beforeRemove(const MetadataObject entity, UserId by) {
    // the elements of a deleted definition may always be cleaned up
    if (!definitions.getDefinition(entity.tenantId, entity.definitionId).isNull)
      requireDraft(entity.tenantId, entity.definitionId);
  }

  UsecaseResult generateDefinition(TenantId tenantId, AppDefinitionId id, UserId by) {
    return guarded(() {
      auto def = requireDraft(tenantId, id);
      auto elements = elementsOf(tenantId, id);
      if (elements.length == 0)
        return rejected("The definition has no metadata objects", id.value);
      auto errors = MetadataModel.validateReferences(elements);
      if (errors.length)
        return rejected(errors.join("; "), id.value);
      auto dto = AppDefinitionDTO.fromEntity(def);
      dto.definitionFormat = "json";
      dto.definitionContent = MetadataModel.compile(elements, def.schemaVersion).toPrettyString;
      dto.updatedBy = by;
      auto result = definitions.updateDefinition(dto);
      return result.isSuccess ? succeeded(id.value, "Generated from %d metadata object(s)".format(elements.length)) : result;
    });
  }

  protected MetadataObject[] elementsOf(TenantId tenantId, AppDefinitionId id) {
    return repo.findByTenant(tenantId).filter!(e => e.definitionId == id).array;
  }

  protected AppDefinition requireDraft(TenantId tenantId, const AppDefinitionId id) {
    auto def = definitions.getDefinition(tenantId, id);
    if (def.isNull)
      throw new BusinessRuleException("App definition '" ~ id.value ~ "' does not exist");
    if (def.status != DefinitionStatus.draft)
      throw new BusinessRuleException("Only the metadata of draft definitions can be changed (it is "
          ~ enumValue(def.status) ~ ")");
    return def;
  }
}

///
unittest {
  mixin(ShowTest!("ManageMetadataObjectsUseCase"));

  auto t = TenantId("t1");
  auto by = UserId("dev");
  auto definitions = new ManageAppDefinitionsUseCase(new AppDefinitionRepository());
  AppDefinitionDTO dto;
  dto.tenantId = t;
  dto.applicationId = MobileApplicationId("app");
  dto.name = "Main";
  dto.definitionContent = "{}";
  auto defId = AppDefinitionId(definitions.createDefinition(dto).id);

  auto uc = new ManageMetadataObjectsUseCase(new EntityRepository!MetadataObject(), definitions);
  UsecaseResult add(MetadataType type, string name, string moduleName, string config) {
    MetadataObject e;
    e.tenantId = t;
    e.definitionId = defId;
    e.type = type;
    e.name = name;
    e.moduleName = moduleName;
    e.configuration = config;
    return uc.create(e, by);
  }

  assert(uc.generateDefinition(t, defId, by).code == 422); // nothing to compile
  assert(add(MetadataType.object, "Order", "Work", `{"keyProperty": "id", "properties": [{"name": "id"}]}`).isSuccess);
  assert(uc.generateDefinition(t, defId, by).code == 422); // module missing
  assert(add(MetadataType.module_, "Work", "", "{}").isSuccess);
  assert(add(MetadataType.module_, "Work", "", "{}").code == 422); // duplicate
  assert(uc.generateDefinition(t, defId, by).isSuccess);
  assert(definitions.getDefinition(t, defId).definitionContent.canFind("Order"));
  assert(uc.list(TenantId("t2")).length == 0);

  assert(definitions.publishDefinition(t, defId, by).isSuccess);
  assert(add(MetadataType.module_, "Late", "", "{}").code == 422); // published metadata is immutable
}
