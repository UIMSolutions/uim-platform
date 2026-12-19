/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage (integration artifacts) through the composition root:
/// rights (Read, Develop, Configure), ownership of deletes, package checks,
/// folders and usage, the audit trail, both adapters and offboarding; the
/// web console texts in English and German.
module integration_suite_files;

import std.algorithm : canFind;
import std.array : replicate;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import uim.platform.integration_suite;

@safe:

private IsuContainer newContainer(IFileStorage files = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = "0123456789abcdef0123456789abcdef";
  o["passwordIterations"] = 1000;
  o["maxFileBytes"] = 1024;
  auto c = new IsuContainer(loadIsuConfig(o, "/nonexistent"), StorageSetup.init, new ManualClock(nowStdTime()), files);
  c.audit.log = false;
  c.bootstrapTenant("default");
  c.bootstrapTenant("t");
  return c;
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private StoredFile upload(IsuContainer c, Caller who, string name, string content, string folder = "",
  string packageId = "", TenantId tenant = TenantId("t")) {
  UploadFileCommand u;
  u.tenantId = tenant;
  u.caller = who;
  u.fileName = name;
  u.folder = folder;
  u.packageId = packageId;
  u.content = cast(immutable(ubyte)[]) content;
  return c.ports.files.upload(u);
}

/// Upload, list, download and delete with the rights of the callers.
unittest {
  auto c = newContainer();
  auto t = TenantId("t");
  auto dana = as("dana", "Develop");
  auto erik = as("erik", "Develop");
  auto otto = as("otto", "Operate");
  auto boss = as("boss", "Configure");
  with (c.ports) {
    packages.create(createCommand(t, dana, "o2c", PackageInput("Order to Cash")));
    assert(failsWith(IsuErrorKind.forbidden, () { upload(c, otto, "a.xsd", "<xs/>"); }), "Operate may not upload");
    assert(failsWith(IsuErrorKind.invalid, () { upload(c, dana, "a.xsd", ""); }), "empty");
    assert(failsWith(IsuErrorKind.invalid, () { upload(c, dana, "big.bin", "x".replicate(2000)); }), "maxFileBytes");
    assert(failsWith(IsuErrorKind.invalid, () { upload(c, dana, "a.xsd", "x", "../etc"); }), "folder");
    assert(failsWith(IsuErrorKind.notFound, () { upload(c, dana, "a.xsd", "x", "", "nope"); }), "unknown package");

    auto wsdl = upload(c, dana, "C:\\tmp\\orders.wsdl", "<definitions/>", " /wsdl//s4/ ", "o2c");
    assert(wsdl.name == "orders.wsdl" && wsdl.folder == "wsdl/s4" && wsdl.path == "wsdl/s4/orders.wsdl");
    assert(wsdl.mimeType == "application/xml" && wsdl.sizeBytes == 14 && wsdl.sha256.length == 64);
    assert(wsdl.uploadedBy == "dana" && wsdl.packageId == "o2c");
    auto cert = upload(c, erik, "s4.pem", "-----BEGIN CERTIFICATE-----");

    assert(files.list(t, otto).length == 2, "Read lists");
    assert(files.list(t, otto, "wsdl/s4").length == 1 && files.list(t, otto, "").length == 1);
    assert(files.folders(t, otto) == ["wsdl/s4"]);
    assert(files.usage(t, otto) == [2L, 14L + 27]);
    assert(cast(string) files.content(t, wsdl.id, otto) == "<definitions/>");
    assert(files.list(TenantId("default"), otto).length == 0, "tenant isolation");

    assert(failsWith(IsuErrorKind.forbidden, () { files.remove(t, wsdl.id, otto); }), "Operate may not delete");
    assert(failsWith(IsuErrorKind.forbidden, () { files.remove(t, wsdl.id, erik); }), "only the uploader");
    files.remove(t, wsdl.id, dana);
    files.remove(t, cert.id, boss); // Configure deletes any file
    assert(files.list(t, otto).length == 0);
    assert(failsWith(IsuErrorKind.notFound, () { files.get(t, wsdl.id, otto); }));
  }
  assert(c.audit.types.canFind("file.uploaded") && c.audit.types.canFind("file.downloaded")
    && c.audit.types.canFind("file.deleted"));
}

/// The filesystem adapter keeps the files; offboarding removes them.
unittest {
  auto root = buildPath(tempDir, "isu-files-" ~ newResourceId);
  scope (exit)
    if (exists(root))
      (() @trusted => rmdirRecurse(root))();
  auto c = newContainer(new FilesystemFileStorage(root));
  auto provider = TenantId("default");
  auto admin = as("root", "Admin", "Configure");
  c.ports.tenants.create(createCommand(provider, admin, "acme", TenantInput("ACME", "", "free", "active", "boss",
      "boss password 1")));
  upload(c, as("dana", "Develop"), "orders.xsd", "<xs/>", "", "", TenantId("acme"));
  auto again = new FilesystemFileStorage(root);
  assert(again.list(TenantId("acme")).length == 1, "persisted");
  c.ports.tenants.remove(provider, TenantEntryId("acme"), admin);
  assert(again.list(TenantId("acme")).length == 0, "offboarding removes the files");
}

/// Console texts: German complete, status values and scopes translated.
unittest {
  assert(webTextKeys("de") == webTextKeys("en"));
  auto p = new WebPage;
  p.lang = "de";
  assert(p.statusText("started") == "gestartet" && p.statusText("unknownValue") == "unknownValue");
  assert(p.t("nav.flows") == "Integrationsflüsse");
  p.scopes = normalizeScopes(["Develop"]);
  assert(p.can("Operate") && p.can("Read") && !p.can("Configure"));
}
