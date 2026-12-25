/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.usecases.manage.data_tables;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class ManageDataTablesUseCase : ResourceUseCase!DataTable {
  protected IMobileApplicationRepository applications;

  this(IEntityRepository!DataTable repo, IMobileApplicationRepository applications) {
    super(repo);
    this.applications = applications;
  }

  protected override string label() {
    return "Data table";
  }

  protected override void prepare(ref DataTable next, const DataTable previous, UserId by, ref string[] errors) {
    if (!MetadataModel.isIdentifier(next.name))
      errors ~= "name must start with a letter and contain only letters, digits and _";
    if (next.applicationId.isNull)
      errors ~= "applicationId is required";
    if (next.keyField.length == 0)
      errors ~= "keyField is required";
    if (next.records.strip.length == 0)
      next.records = "[]";
    auto count = countRecords(next, errors);
    if (errors.length)
      return;
    if (!applications.existsById(next.tenantId, next.applicationId))
      throw new BusinessRuleException("Mobile application '" ~ next.applicationId.value ~ "' does not exist");
    ensureUnique(repo.findByTenant(next.tenantId).any!(e => e.id != next.id && e.applicationId == next.applicationId
        && e.name == next.name), "Data table '" ~ next.name ~ "' already exists in this application");
    next.recordCount = count;
    if (previous.isNull || previous.records != next.records || previous.keyField != next.keyField) {
      next.revision = previous.revision + 1;
      next.refreshedAt = nowStdTime();
    }
  }

  protected static int countRecords(const DataTable table, ref string[] errors) {
    Json rows;
    try
      rows = parseJsonString(table.records);
    catch (Exception) {
      errors ~= "records is not valid JSON";
      return 0;
    }
    if (rows.type != Json.Type.array) {
      errors ~= "records must be a JSON array";
      return 0;
    }
    bool[string] keys;
    foreach (row; rows.get!(Json[])) {
      auto key = row.type == Json.Type.object ? table.keyField in row : null;
      auto text = key is null ? "" : key.toString;
      if (text.length == 0 || text == "null" || text == `""`) {
        errors ~= "every record needs a value for '" ~ table.keyField ~ "'";
        return 0;
      }
      if (text in keys) {
        errors ~= "duplicate key " ~ text;
        return 0;
      }
      keys[text] = true;
    }
    return cast(int) rows.length;
  }
}

///
unittest {
  mixin(ShowTest!("ManageDataTablesUseCase"));

  auto t = TenantId("t1");
  auto apps = new MobileApplicationRepository();
  apps.save(MobileApplication(t, MobileApplicationId("app")));
  auto uc = new ManageDataTablesUseCase(new EntityRepository!DataTable(), apps);
  DataTable d;
  d.tenantId = t;
  d.applicationId = MobileApplicationId("app");
  d.name = "Priorities";
  d.records = `[{"id": 1, "text": "high"}, {"id": 2, "text": "low"}]`;
  auto r = uc.create(d, UserId("u"));
  assert(r.isSuccess, r.message);
  auto stored = uc.get(t, r.id);
  assert(stored.recordCount == 2 && stored.revision == 1);
  stored.description = "changed";
  assert(uc.update(stored, UserId("u")).isSuccess && uc.get(t, r.id).revision == 1); // same records
  stored.records = `[{"id": 1}]`;
  assert(uc.update(stored, UserId("u")).isSuccess && uc.get(t, r.id).revision == 2);
  stored.records = `[{"id": 1}, {"id": 1}]`;
  assert(uc.update(stored, UserId("u")).code == 400);
}
