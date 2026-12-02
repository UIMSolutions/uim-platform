/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Databricks workspace: the deployment (region, cloud, storage root)
/// every other object belongs to. Only a running workspace starts clusters
/// and SQL warehouses and runs jobs.
module uim.platform.databricks.domain.entities.workspace;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct Workspace {
  mixin TenantEntity!WorkspaceId;

  string name;
  string description;
  string region;
  CloudProvider cloudProvider = CloudProvider.aws;
  WorkspaceTier tier = WorkspaceTier.premium;
  WorkspaceStatus status = WorkspaceStatus.running;
  string url; /// "" = derived (https://<id>.cloud.databricks.com)
  string storageRoot; /// root bucket / container of the workspace
  string credentialId; /// cloud credential (no secret, only its name)
  long statusChangedAt;

  bool isRunning() const {
    return status == WorkspaceStatus.running;
  }

  /// The URL of the workspace (configured or derived from the id).
  string effectiveUrl() const {
    return url.length ? url : "https://" ~ id.value ~ ".cloud.databricks.com";
  }

  void validate() const {
    requireId(id.value, "workspaceId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireText(region, "region");
    requireMaxLength(region, 64, "region");
    requireOptionalUrl(url, "url");
    requireOptionalStorageLocation(storageRoot, "storageRoot");
    requireMaxLength(credentialId, 200, "credentialId");
  }
}

///
unittest {
  Workspace w;
  w.id = WorkspaceId("analytics");
  assert(failsWith(DbxErrorKind.invalid, () { w.validate(); }), "name required");
  w.name = "Analytics";
  w.region = "eu-central-1";
  w.validate();
  assert(w.isRunning && w.effectiveUrl == "https://analytics.cloud.databricks.com");
  w.storageRoot = "ftp://nope";
  assert(failsWith(DbxErrorKind.invalid, () { w.validate(); }));
}
