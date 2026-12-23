/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: repositories, folders
/// and documents (references, unique names, quotas, deletes in use, the
/// folder tree, check-out / check-in and versions, content uploads, the
/// lifecycle, permissions of restricted documents, repository checks),
/// tenants (onboarding, plan quotas, suspension, offboarding), the scopes
/// (Read / Write / Manage / Admin), the built-in login (users, roles,
/// profile, password, locks), the OData engine with scope enforcement,
/// notifications, the central search, demo content, housekeeping and every
/// storage backend (MongoDB only with DMS_INTEGRATION_TEST_MONGO_URI).
module backend.tests.dms_integration_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.range : iota;
import std.string : replace, startsWith, toLower;
import std.uuid : randomUUID;
import uim.platform.dms_integration;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private DmsContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null,
  IFileStorage files = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new DmsContainer(loadDmsConfig(o, "/nonexistent"), storage,
    clock !is null ? clock : new ManualClock(parseIsoTime("2026-06-01")), files !is null ? files : new MemoryFileStorage);
  c.audit.log = false;
  c.bootstrapTenant("t");
  return c;
}

private TenantId t() {
  return TenantId("t");
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private auto system() {
  return Caller.system;
}

private RepositoryInput repository(string name, string type = "managed", string url = "") {
  RepositoryInput i;
  i.name = name;
  i.repositoryType = type;
  i.externalUrl = url;
  if (type != "managed") {
    i.cmisVersion = "1.1";
    i.technicalUser = "TECH";
  }
  return i;
}

private FolderInput folder(string name, string parent = "", string repositoryId = "corp") {
  FolderInput i;
  i.repositoryId = repositoryId;
  i.parentFolderId = parent;
  i.name = name;
  return i;
}

private DocumentInput document(string name, string folderId = "", string repositoryId = "corp") {
  DocumentInput i;
  i.repositoryId = repositoryId;
  i.folderId = folderId;
  i.name = name;
  i.documentType = "contract";
  i.tags = ["legal"];
  return i;
}

private ContentInput content(string fileName, string text) {
  return ContentInput(fileName, cast(immutable(ubyte)[]) text.idup, "test");
}

/// Repositories, folders and documents with versions and the lifecycle, on any storage.
private void contentFlow(DmsContainer c) {
  with (c.ports) {
    auto mia = as("mia", "Manage");
    auto eli = as("eli", "Write");
    auto corp = repositories.create(createCommand(t, mia, "corp", repository("Corporate")));
    assert(corp.isDefault, "the first repository is the default");
    folders.create(createCommand(t, eli, "legal", folder("Legal")));
    auto nda = folders.create(createCommand(t, eli, "nda", folder("NDAs", "legal")));
    assert(nda.path == "/Legal/NDAs" && nda.depth == 1, nda.path);
    auto d = documents.create(createCommand(t, eli, "msa", document("MSA", "legal")));
    assert(d.versionLabel == "1.0" && d.versionCount == 0 && !d.hasContent && d.status == DocumentStatus.draft);
    d = documents.setContent(t, DocumentId("msa"), content("msa.txt", "first"), eli);
    assert(d.versionLabel == "1.0" && d.versionCount == 1 && d.mimeType == "text/plain" && d.sizeBytes == 5,
      "the first content is version 1.0");
    d = documents.setContent(t, DocumentId("msa"), content("msa.txt", "second"), eli);
    assert(d.versionLabel == "1.1" && d.versionCount == 2, "new content without a check-out: a minor version");
    documents.checkOut(t, DocumentId("msa"), eli);
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.setContent(t, DocumentId("msa"), content("msa.txt", "x"), as("bob", "Write"));
      }), "checked out by eli");
    documents.setContent(t, DocumentId("msa"), content("msa-v2.txt", "working copy"), eli);
    assert(documents.get(t, DocumentId("msa"), eli).versionCount == 2, "the working copy is no version");
    d = documents.checkIn(t, DocumentId("msa"), CheckInInput(true, "Release 2"), eli);
    assert(d.versionLabel == "2.0" && d.versionCount == 3 && !d.isCheckedOut && d.fileName == "msa-v2.txt");
    auto versions = documents.versions(t, DocumentId("msa"), eli);
    assert(versions.map!(v => v.versionLabel).array == ["2.0", "1.1", "1.0"], versions.map!(v => v.versionLabel).array.to!string);
    assert(versions[0].comment == "Release 2" && versions[0].isMajorVersion && !versions[1].isMajorVersion);
    assert(cast(string) documents.versionContent(t, versions[2].id, eli).content == "first");
    assert(cast(string) documents.content(t, DocumentId("msa"), eli).content == "working copy");
    // a check-out that is cancelled restores the content of the last version
    documents.checkOut(t, DocumentId("msa"), eli);
    documents.setContent(t, DocumentId("msa"), content("scrap.txt", "scrap"), eli);
    d = documents.cancelCheckOut(t, DocumentId("msa"), eli);
    assert(d.fileName == "msa-v2.txt" && cast(string) documents.content(t, DocumentId("msa"), eli).content == "working copy");
    // lifecycle
    assert(documents.transition(t, DocumentId("msa"), DocumentAction.activate, eli).status == DocumentStatus.active);
    assert(failsWith(DmsErrorKind.forbidden, () {
        documents.transition(t, DocumentId("msa"), DocumentAction.archive, eli);
      }), "archiving needs Manage");
    documents.transition(t, DocumentId("msa"), DocumentAction.archive, mia);
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.update(updateCommand(t, eli, "msa", document("Renamed"), "name"));
      }), "archived documents are read only");
    documents.transition(t, DocumentId("msa"), DocumentAction.restore, mia);
    auto check = repositories.check(t, RepositoryId("corp"), mia);
    assert(check.ok && check.status == "active");
    assert(documents.countByStatus(t, system)[DocumentStatus.draft] == 1);
    assert(repositories.usedBytes(t, RepositoryId("corp")) == 5 + 6 + 12, repositories.usedBytes(t, RepositoryId("corp")).to!string);
  }
}

///
unittest {
  auto c = newContainer();
  contentFlow(c);
  foreach (type; ["repository.created", "folder.created", "document.contentUpdated", "document.checkedOut",
      "document.checkedIn", "document.checkOutCancelled", "document.activated", "document.archived", "document.restored"])
    assert(c.audit.types.canFind(type), type);
  // deleting the document removes its versions and its content files
  c.ports.documents.remove(t, DocumentId("msa"), as("mia", "Manage"));
  assert(c.repositories.versions.countAll(t) == 0 && c.fileStorage.list(t).length == 0);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-dms-integration-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  contentFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  contentFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.repositories.list(t, system).length == 1 && other.ports.folders.list(t, system).length == 2);
  auto msa = other.ports.documents.get(t, DocumentId("msa"), system);
  assert(msa.versionLabel == "2.0" && msa.tags == ["legal"] && msa.folderId == FolderId("legal"));
  assert(other.ports.documents.versions(t, DocumentId("msa"), system).length == 3);

  auto mongoUri = () @trusted { return environment.get("DMS_INTEGRATION_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_dms_integration_test_" ~ randomUUID.toString[0 .. 8];
    contentFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// References, unique names, immutable attributes, the folder tree, deletes in use and the scopes.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto mia = as("mia", "Manage");
    auto eli = as("eli", "Write");
    auto vic = as("vic", "Read");
    assert(failsWith(DmsErrorKind.forbidden, () { repositories.create(createCommand(t, eli, "x", repository("X"))); }));
    assert(failsWith(DmsErrorKind.invalid, () { documents.create(createCommand(t, eli, "d0", document("D", "", ""))); }),
      "no default repository yet");
    repositories.create(createCommand(t, mia, "corp", repository("Corporate")));
    assert(failsWith(DmsErrorKind.conflict, () { repositories.create(createCommand(t, mia, "c2", repository("corporate"))); }),
      "names are unique (case insensitive)");
    assert(failsWith(DmsErrorKind.invalid, () {
        repositories.create(createCommand(t, mia, "sp", repository("SharePoint", "sharepoint", "")));
      }), "connected repositories need an address");
    auto sp = repositories.create(createCommand(t, mia, "sp", repository("SharePoint", "sharepoint", "https://sp.example.com")));
    assert(!sp.isDefault);
    assert(failsWith(DmsErrorKind.invalid, () {
        repositories.update(updateCommand(t, mia, "corp", repository("Corporate", "sharepoint"), "repositoryType"));
      }), "the type is fixed");
    auto makeDefault = repository("SharePoint", "sharepoint", "https://sp.example.com");
    makeDefault.isDefault = true;
    repositories.update(updateCommand(t, mia, "sp", makeDefault, "isDefault"));
    assert(repositories.defaultRepository(t) == RepositoryId("sp") && !repositories.get(t, RepositoryId("corp"), vic).isDefault);
    // folders
    assert(failsWith(DmsErrorKind.forbidden, () { folders.create(createCommand(t, vic, "f", folder("F"))); }));
    folders.create(createCommand(t, eli, "a", folder("A")));
    folders.create(createCommand(t, eli, "b", folder("B", "a")));
    folders.create(createCommand(t, eli, "c", folder("C", "b")));
    assert(failsWith(DmsErrorKind.conflict, () { folders.create(createCommand(t, eli, "a2", folder("a"))); }),
      "names are unique per parent");
    folders.create(createCommand(t, eli, "b2", folder("A", "b")));
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        folders.update(updateCommand(t, eli, "a", folder("A", "c"), "parentFolderId"));
      }), "no cycles");
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        folders.create(createCommand(t, eli, "x", folder("X", "a", "sp")));
      }), "the parent lies in another repository");
    folders.update(updateCommand(t, eli, "a", folder("Archive"), "name"));
    assert(folders.get(t, FolderId("c"), vic).path == "/Archive/B/C", "paths below a renamed folder follow");
    assert(folders.children(t, RepositoryId("corp"), FolderId("b"), vic).length == 2);
    // documents
    documents.create(createCommand(t, eli, "d1", document("Offer", "c")));
    assert(failsWith(DmsErrorKind.conflict, () { documents.create(createCommand(t, eli, "d2", document("offer", "c"))); }),
      "names are unique per folder");
    documents.create(createCommand(t, eli, "d2", document("Offer", "b")));
    assert(documents.create(createCommand(t, eli, "d3", document("Default", "", ""))).repositoryId == RepositoryId("sp"),
      "the default repository");
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.create(createCommand(t, eli, "d4", document("Wrong", "c", "sp")));
      }), "the folder lies in another repository");
    assert(failsWith(DmsErrorKind.invalid, () {
        documents.update(updateCommand(t, eli, "d1", document("Offer", "", "sp"), "repositoryId"));
      }), "documents stay in their repository");
    assert(failsWith(DmsErrorKind.ruleViolation, () { folders.remove(t, FolderId("c"), mia); }), "not empty");
    assert(failsWith(DmsErrorKind.forbidden, () { folders.remove(t, FolderId("b2"), eli); }), "deleting needs Manage");
    folders.remove(t, FolderId("b2"), mia);
    assert(failsWith(DmsErrorKind.ruleViolation, () { repositories.remove(t, RepositoryId("corp"), mia); }), "has content");
    assert(failsWith(DmsErrorKind.forbidden, () { documents.remove(t, DocumentId("d1"), eli); }));
    // a repository in maintenance is read only
    auto maintenance = repository("Corporate");
    maintenance.status = "maintenance";
    repositories.update(updateCommand(t, mia, "corp", maintenance, "status"));
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.update(updateCommand(t, eli, "d1", document("Offer 2", "c"), "name"));
      }));
    assert(documents.get(t, DocumentId("d1"), vic).name == "Offer", "but readable");
    // content rules
    auto pdfOnly = repository("SharePoint", "sharepoint", "https://sp.example.com");
    pdfOnly.allowedMimeTypes = ["application/pdf"];
    pdfOnly.capacityLimitBytes = 10;
    repositories.update(updateCommand(t, mia, "sp", pdfOnly, "allowedMimeTypes", "capacityLimitBytes"));
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.setContent(t, DocumentId("d3"), content("x.txt", "text"), eli);
      }), "MIME type");
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.setContent(t, DocumentId("d3"), content("x.pdf", "more than ten bytes"), eli);
      }), "capacity");
    documents.setContent(t, DocumentId("d3"), content("x.pdf", "%PDF-1.7"), eli);
    assert(failsWith(DmsErrorKind.ruleViolation, () { documents.checkIn(t, DocumentId("d3"), CheckInInput(), eli); }),
      "not checked out");
    documents.checkOut(t, DocumentId("d3"), eli);
    assert(failsWith(DmsErrorKind.ruleViolation, () { documents.checkOut(t, DocumentId("d3"), mia); }));
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.transition(t, DocumentId("d3"), DocumentAction.activate, eli);
      }), "check in first");
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.cancelCheckOut(t, DocumentId("d3"), as("bob", "Write"));
      }), "only the user or a manager");
    documents.cancelCheckOut(t, DocumentId("d3"), mia);
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        documents.transition(t, DocumentId("d2"), DocumentAction.activate, eli);
      }), "no content to release");
  }
}

/// Permissions: restricted documents, inheritance, levels and expiry.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  with (c.ports) {
    auto mia = as("mia", "Manage");
    auto eli = as("eli", "Write");
    auto bob = as("bob", "Write");
    repositories.create(createCommand(t, mia, "corp", repository("Corporate")));
    folders.create(createCommand(t, eli, "legal", folder("Legal")));
    folders.create(createCommand(t, eli, "nda", folder("NDAs", "legal")));
    auto secret_ = document("NDA Globex", "nda");
    secret_.confidentiality = "confidential";
    documents.create(createCommand(t, eli, "nda1", secret_));
    documents.create(createCommand(t, eli, "open", document("Open", "nda")));
    assert(documents.get(t, DocumentId("nda1"), eli).isRestricted, "the creator sees it");
    assert(failsWith(DmsErrorKind.notFound, () { documents.get(t, DocumentId("nda1"), bob); }));
    assert(documents.list(t, bob).length == 1 && documents.list(t, mia).length == 2);
    assert(!search.search(t, "globex", 10, bob).any!(h => h.id == "nda1"), "not found by others");
    PermissionInput p;
    p.repositoryId = "corp";
    p.folderId = "legal";
    p.principalId = "bob";
    assert(failsWith(DmsErrorKind.forbidden, () { permissions.create(createCommand(t, eli, "p1", p)); }));
    permissions.create(createCommand(t, mia, "p1", p));
    assert(failsWith(DmsErrorKind.conflict, () { permissions.create(createCommand(t, mia, "p2", p)); }), "one entry per principal");
    assert(documents.get(t, DocumentId("nda1"), bob).name == "NDA Globex", "inherited from the parent folder");
    assert(failsWith(DmsErrorKind.forbidden, () {
        documents.update(updateCommand(t, bob, "nda1", document("Mine", "nda"), "name"));
      }), "read only");
    p.level = "write";
    permissions.update(updateCommand(t, mia, "p1", p, "level"));
    documents.update(updateCommand(t, bob, "nda1", document("NDA Globex 2026", "nda"), "name"));
    assert(failsWith(DmsErrorKind.invalid, () {
        permissions.update(updateCommand(t, mia, "p1", PermissionInput("corp", "nda"), "folderId"));
      }), "the target is fixed");
    auto other = p;
    other.folderId = "";
    other.documentId = "nope";
    assert(failsWith(DmsErrorKind.notFound, () { permissions.create(createCommand(t, mia, "p3", other)); }));
    // stopping the inheritance
    auto stop = folder("NDAs", "legal");
    stop.inheritPermissions = false;
    folders.update(updateCommand(t, eli, "nda", stop, "inheritPermissions"));
    assert(failsWith(DmsErrorKind.notFound, () { documents.get(t, DocumentId("nda1"), bob); }));
    // a role entry on the document, expiring
    PermissionInput role;
    role.repositoryId = "corp";
    role.documentId = "nda1";
    role.principalType = "role";
    role.principalId = "Write";
    role.validTo = "2026-06-30";
    permissions.create(createCommand(t, mia, "p4", role));
    assert(documents.get(t, DocumentId("nda1"), bob).name == "NDA Globex 2026");
    assert(permissions.ofTarget(t, "document", "nda1", bob).length == 1);
    clock.advance(31 * 86_400);
    assert(failsWith(DmsErrorKind.notFound, () { documents.get(t, DocumentId("nda1"), bob); }), "expired");
    assert(housekeeping.run(t, UserId("system")).expiredPermissions == 1 && permissions.list(t, mia).length == 1);
    documents.remove(t, DocumentId("nda1"), mia);
    documents.remove(t, DocumentId("open"), mia);
    folders.remove(t, FolderId("nda"), mia);
    folders.remove(t, FolderId("legal"), mia);
    assert(permissions.list(t, mia).length == 0, "the entries go with their folder");
  }
}

/// Multi tenancy: onboarding, plan quotas, suspension and offboarding.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto provider = TenantId("default");
  auto admin = as("root", "Admin");
  with (c.ports) {
    TenantInput i;
    i.name = "ACME";
    i.plan = "free";
    i.adminPassword = "acme admin password";
    i.maxDocuments = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(DmsErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).documents == 2 && tenants.quotaOf(acme).repositories == 1);
    repositories.create(createCommand(acme, system, "corp", repository("A")));
    assert(failsWith(DmsErrorKind.ruleViolation, () {
        repositories.create(createCommand(acme, system, "b", repository("B")));
      }), "repository quota");
    documents.create(createCommand(acme, system, "x", document("X")));
    documents.create(createCommand(acme, system, "y", document("Y")));
    assert(failsWith(DmsErrorKind.ruleViolation, () { documents.create(createCommand(acme, system, "z", document("Z"))); }),
      "document quota");
    assert(failsWith(DmsErrorKind.notFound, () { documents.get(t, DocumentId("x"), system); }), "tenants are isolated");
    assert(failsWith(DmsErrorKind.notFound, () { documents.create(createCommand(t, system, "x", document("X"))); }),
      "no repository of another tenant");
    repositories.create(createCommand(t, system, "corp", repository("A")));
    assert(repositories.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).documentQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(DmsErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(DmsErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(documents.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
  }
}

/// The built-in login: users, roles, tokens, profile, password, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "dana";
  r.password = "developer password";
  r.roles = ["Manager"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(DmsErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Write", "Manage"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dana" && ctx.hasScope("Manage"));

  // the own profile and password
  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("dana");
  profile.language = "de";
  profile.displayName = "Dana Developer";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Dana Developer");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("dana");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new developer password";
  assert(failsWith(DmsErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(DmsErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      DmsErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(DmsErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(DmsErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(DmsErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(DmsErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(DmsErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Manager"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Write"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Write"), role.scopes.to!string);
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, actions, statistics and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  RequestContext viewer;
  viewer.tenantId = "t";
  viewer.userId = "vic";
  viewer.scopes = ["Read"];
  viewer.authenticated = true;
  RequestContext editor = viewer;
  editor.userId = "eli";
  editor.scopes = ["Read", "Write"];
  RequestContext manager = viewer;
  manager.userId = "mia";
  manager.scopes = ["Read", "Write", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("corp"), "name": Json("Corporate"), "repositoryType": Json("managed"),
      "capacityLimitBytes": Json(10_000_000_000L)]);
  assert(status(() { c.engine.create(editor, "Repositories", body_); }) == 403);
  auto row = c.engine.create(manager, "Repositories", body_);
  assert(row["status"].get!string == "active" && row["documents"].get!long == 0 && row["isDefault"].get!bool, row.toString);
  c.engine.create(editor, "Folders", Json(["id": Json("legal"), "repositoryId": Json("corp"), "name": Json("Legal")]));
  auto d = c.engine.create(editor, "Documents", Json(["id": Json("msa"), "name": Json("MSA"), "folderId": Json("legal"),
      "repositoryId": Json("corp"), "tags": Json([Json("legal")]), "status": Json("active"), "majorVersion": Json(7)]));
  assert(d["status"].get!string == "draft" && d["majorVersion"].get!long == 1 && d["folderPath"].get!string == "/Legal",
    "computed properties are dropped");
  assert(status(() { c.engine.create(editor, "Documents", Json(["name": Json("x"), "color": Json("red")])); }) == 400,
    "unknown properties");
  assert(status(() { c.engine.invoke(viewer, "CheckOutDocument", Json(["id": Json("msa")])); }) == 403);
  auto out_ = c.engine.invoke(editor, "CheckOutDocument", Json(["id": Json("msa")]));
  assert(out_["checkedOut"].get!bool && out_["checkedOutBy"].get!string == "eli" && out_["checkedOutAt"].type == Json.Type.string);
  c.ports.documents.setContent(t, DocumentId("msa"), content("msa.pdf", "%PDF"), Caller.withScopes("eli", ["Read", "Write"]));
  auto in_ = c.engine.invoke(editor, "CheckInDocument", Json(["id": Json("msa"), "major": Json(true), "comment": Json("v1")]));
  assert(in_["versionLabel"].get!string == "1.0" && !in_["checkedOut"].get!bool && in_["hasContent"].get!bool, in_.toString);
  auto listed = c.engine.query(viewer, "Documents", ["$filter": "status eq 'draft' and folderId eq 'legal'"]);
  assert(listed.total == 1 && listed.rows[0]["tagsText"].get!string == "legal");
  assert(c.engine.read(viewer, "Repositories", "corp")["documents"].get!long == 1);
  assert(c.engine.read(viewer, "Repositories", "corp")["capacityLimitBytes"].get!long == 10_000_000_000L, "Int64");
  auto versions = c.engine.query(viewer, "DocumentVersions", ["$filter": "documentId eq 'msa'"]);
  assert(versions.total == 1 && versions.rows[0]["documentName"].get!string == "MSA" && versions.rows[0]["comment"].get!string == "v1");
  assert(status(() { c.engine.create(manager, "DocumentVersions", Json(["documentId": Json("msa")])); }) >= 400,
    "versions are read only");
  auto activated = c.engine.invoke(editor, "ActivateDocument", Json(["id": Json("msa")]));
  assert(activated["status"].get!string == "active");
  assert(status(() { c.engine.invoke(editor, "ArchiveDocument", Json(["id": Json("msa")])); }) == 403);
  auto perm = c.engine.create(manager, "Permissions", Json(["repositoryId": Json("corp"), "folderId": Json("legal"),
      "principalType": Json("everyone"), "level": Json("read")]));
  assert(perm["targetKind"].get!string == "folder" && perm["targetName"].get!string == "/Legal", perm.toString);
  auto checked = c.engine.invoke(manager, "CheckRepository", Json(["id": Json("corp")]));
  assert(checked["ok"].get!bool, checked.toString);
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["documents"].get!long == 1 && stats["activeDocuments"].get!long == 1 && stats["versions"].get!long == 1
      && stats["checkInsLast24h"].get!long == 1 && stats["storageBytes"].get!long == 4, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.invoke(editor, "CancelCheckOut", Json(["id": Json("msa")]));
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 422 && e.msg.canFind("nicht ausgecheckt"), e.msg);
  }
}

/// Notifications (changes of others, failing repositories, check-outs, expiry) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  with (c.ports) {
    auto mia = as("mia", "Manage");
    auto eli = as("eli", "Write");
    repositories.create(createCommand(t, mia, "corp", repository("Corporate")));
    auto gone = folder("Gone");
    folders.create(createCommand(t, eli, "gone", gone));
    folders.remove(t, FolderId("gone"), mia);
    auto msa = document("Master Agreement");
    msa.tags = ["board"];
    msa.validTo = "2026-06-20";
    documents.create(createCommand(t, eli, "msa", msa));
    documents.setContent(t, DocumentId("msa"), content("msa.txt", "x"), eli);
    documents.transition(t, DocumentId("msa"), DocumentAction.activate, eli);
    assert(!notifications.list(t, as("eli", "Read"), "en").any!(n => n.kind == "change" && n.targetId == "msa"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes.any!(n => n.kind == "change" && n.targetType == "document" && n.targetId == "msa"
        && n.title.canFind("Master Agreement")), notes.map!(n => n.title).array.to!string);
    assert(notes.any!(n => n.title.canFind("Gone") && n.targetId.length == 0), "the name of what was deleted");
    assert(notes.any!(n => n.kind == "expiring" && n.targetId == "msa"), "expires within 30 days");

    // a connected repository whose check fails
    repositories.create(createCommand(t, mia, "sp", repository("SharePoint", "sharepoint", "http://sp.example.com")));
    repositories.check(t, RepositoryId("sp"), mia);
    notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes.any!(n => n.kind == "repositoryError" && n.targetId == "sp" && n.description.canFind("https")),
      notes.map!(n => n.description).array.to!string);

    // long check-outs
    documents.create(createCommand(t, eli, "spec", document("Portal Spec")));
    documents.checkOut(t, DocumentId("spec"), eli);
    clock.advance(8 * 86_400);
    assert(notifications.list(t, eli, "en").any!(n => n.kind == "checkedOut"));
    assert(notifications.list(t, mia, "en").any!(n => n.kind == "checkedOutOthers" && n.targetId == "spec"));
    assert(!notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "checkedOutOthers"), "managers only");
    clock.advance(15 * 86_400);
    assert(notifications.list(t, mia, "en").any!(n => n.kind == "expired"));
    assert(housekeeping.run(t, UserId("system")).expiredDocuments == 1);
    assert(documents.get(t, DocumentId("msa"), mia).status == DocumentStatus.obsolete);

    auto vic = as("vic", "Read");
    assert(search.search(t, "master", 10, vic)[0].type == "document");
    assert(search.search(t, "board", 10, vic).any!(x => x.id == "msa"), "tags are searched");
    assert(search.search(t, "sharepoint", 10, vic).any!(x => x.type == "repository"));
    assert(!search.search(t, "admin", 10, vic).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
  }
}

/// Demo content, the capabilities and the housekeeping.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"));
  assert(r.repositories == 2 && r.folders == 7 && r.documents == 5 && r.versions == 6 && r.permissions == 3,
    resultJson(r).toString);
  assert(failsWith(DmsErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.repositories == 2 && s.failedRepositories == 1 && s.folders == 7, s.to!string);
  assert(s.activeDocuments == 3 && s.draftDocuments == 1 && s.archivedDocuments == 1 && s.checkedOutDocuments == 1,
    s.to!string);
  assert(s.restrictedDocuments == 1 && s.versions == 6 && s.permissions == 3, s.to!string);
  assert(c.ports.documents.get(t, DocumentId("msa-acme"), Caller.system).versionLabel == "2.0");
  assert(c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "repositoryError" && n.targetId == "sharepoint"));
  assert(failsWith(DmsErrorKind.notFound, () { c.ports.documents.get(t, DocumentId("nda-globex"), as("vic", "Read")); }),
    "confidential");
  assert(c.ports.documents.get(t, DocumentId("travel-policy"), as("vic", "Read")).status == DocumentStatus.active);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4 && caps["enumerations"]["RepositoryType"].length == 7, caps.toString);
  clock.advance(40 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.checkedRepositories == 1 && h.failedRepositories == 1 && h.logEntries > 0, resultJson(h).toString);
  assert(c.ports.housekeeping.run(t, UserId("system")).checkedRepositories == 0, "checked again only when due");
}
