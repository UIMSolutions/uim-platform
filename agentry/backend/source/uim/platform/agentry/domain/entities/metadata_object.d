/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.metadata_object;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// One element of an Agentry application project: module, object, transaction,
/// fetch, screen set, rule … The elements of an app definition are compiled
/// into its metadata document (GenerateAppDefinition).
struct MetadataObject {
  mixin TenantEntity!(MetadataObjectId);

  AppDefinitionId definitionId;
  MetadataType type = MetadataType.object;
  string name; /// identifier, unique per definition, type and module
  string moduleName; /// the module it belongs to ("" for modules and application wide elements)
  string displayName;
  string description;
  string configuration = "{}"; /// JSON object, its members depend on the type
  int position; /// order within its type
}
