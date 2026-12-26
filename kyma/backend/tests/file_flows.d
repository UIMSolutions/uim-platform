/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage on the wired container: permissions, tenants and limits.
module file_flows;

version (unittest):

import uim.platform.kyma;

@safe:

private KymaCaller caller(string tenant, string[] scopes) {
  return KymaCaller(TenantId(tenant), UserId("ada"), scopes);
}

private int statusOf(scope void delegate() @safe action) {
  try
    action();
  catch (KymaException e)
    return e.status;
  return 0;
}

unittest {
  KymaConfig cfg;
  cfg.storage = "memory";
  auto container = buildContainer(cfg);
  auto files = new ManageFilesUseCase(container.repositories, container.publisher, FileLimits(4, 10));
  auto developer = caller("a", [viewerScope, developerScope]), viewer = caller("a", [viewerScope]);
  auto other = caller("b", [viewerScope, developerScope]);
  immutable(ubyte)[] four = [1, 2, 3, 4];

  auto file = files.upload(developer, FileSpec("C:\\temp\\x.txt", "/docs//2026/"), four);
  assert(file.name == "x.txt" && file.path == "docs/2026/x.txt" && file.sizeBytes == 4 && file.sha256.length == 64);
  assert(files.content(viewer, file.id) == four && files.list(viewer).length == 1);

  // permissions
  assert(statusOf(() { files.upload(viewer, FileSpec("y"), four); }) == 403);
  assert(statusOf(() { files.remove(viewer, file.id); }) == 403);
  assert(statusOf(() { files.list(caller("a", [])); }) == 403);

  // other tenants do not see it
  assert(files.list(other).length == 0 && files.usage(other).bytes == 0);
  assert(statusOf(() { files.get(other, file.id); }) == 404);
  assert(statusOf(() { files.content(other, file.id); }) == 404);
  assert(statusOf(() { files.remove(other, file.id); }) == 404);

  // names and limits
  assert(statusOf(() { files.upload(developer, FileSpec("y", "../up"), four); }) == 422);
  assert(statusOf(() { files.upload(developer, FileSpec("y"), []); }) == 422);
  assert(statusOf(() { files.upload(developer, FileSpec("y"), four ~ cast(ubyte) 5); }) == 413);
  files.upload(developer, FileSpec("y"), four);
  assert(statusOf(() { files.upload(developer, FileSpec("z"), four); }) == 409, "the tenant is full");
  files.upload(other, FileSpec("z"), four);

  files.remove(developer, file.id);
  assert(statusOf(() { files.get(developer, file.id); }) == 404 && files.usage(viewer).bytes == 4);
}
