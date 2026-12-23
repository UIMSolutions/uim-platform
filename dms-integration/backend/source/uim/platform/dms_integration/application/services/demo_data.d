/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Demo content of an empty tenant, created through the driving ports so
/// every business rule applies: a managed repository with a folder tree,
/// contracts, policies and specifications in several states and versions
/// (one checked out, one confidential with permissions, one archived) and
/// a SharePoint repository connected via CMIS whose check fails.
module uim.platform.dms_integration.application.services.demo_data;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

SeedResult seedDemoData(DmsPorts ports, TenantId t, UserId actor) @trusted {
  auto system = Caller.system(actor.value);
  if (ports.repositories.list(t, system).length > 0 || ports.documents.list(t, system).length > 0)
    throw DmsException.ruleViolation("rule.seedNotEmpty", t.value);
  SeedResult r;
  auto manager = Caller.system("mia.manager");
  auto editor = Caller.system("eli.editor");

  void repository(string id, string name, string description, string type, string url = "", string cmis = "none",
    string user = "", string[] mimeTypes = null) {
    RepositoryInput i;
    i.name = name;
    i.description = description;
    i.repositoryType = type;
    i.externalUrl = url;
    i.cmisVersion = cmis;
    i.technicalUser = user;
    i.allowedMimeTypes = mimeTypes;
    i.fullTextSearchEnabled = type == "managed";
    ports.repositories.create(createCommand(t, manager, id, i));
    ports.repositories.check(t, RepositoryId(id), manager);
    r.repositories++;
  }

  repository("corporate", "Corporate Documents", "Contracts, policies and specifications of the company", "managed");
  // a connected repository whose address is not https: the check fails
  repository("sharepoint", "SharePoint Projects", "Project sites of SharePoint Online, connected via CMIS 1.1",
    "sharepoint", "http://sharepoint.example.com/_vti_bin/cmis/rest", "1.1", "SP_DMS_TECH");

  void folder(string id, string name, string parent, string description, string type = "standard") {
    FolderInput i;
    i.repositoryId = "corporate";
    i.parentFolderId = parent;
    i.name = name;
    i.description = description;
    i.folderType = type;
    ports.folders.create(createCommand(t, manager, id, i));
    r.folders++;
  }

  folder("legal", "Legal", "", "Contracts and agreements");
  folder("contracts", "Contracts", "legal", "Customer and supplier contracts");
  folder("nda", "NDAs", "legal", "Non-disclosure agreements");
  folder("hr", "HR", "", "Human resources");
  folder("policies", "Policies", "hr", "Company policies");
  folder("engineering", "Engineering", "", "Specifications and drawings");
  folder("archive", "Archive", "", "Archived documents", "archive");

  immutable(ubyte)[] text(string s) {
    return cast(immutable(ubyte)[]) s.idup;
  }

  void document(string id, string name, string folderId, string type, string description, string fileName,
    string content, string[] tags, string confidentiality = "internal", string validTo = "") {
    DocumentInput i;
    i.repositoryId = "corporate";
    i.folderId = folderId;
    i.name = name;
    i.description = description;
    i.documentType = type;
    i.confidentiality = confidentiality;
    i.language = "en";
    i.tags = tags;
    i.validTo = validTo;
    ports.documents.create(createCommand(t, editor, id, i));
    ports.documents.setContent(t, DocumentId(id), ContentInput(fileName, text(content), "demo"), editor);
    r.documents++;
    r.versions++;
  }

  document("msa-acme", "Master Service Agreement ACME", "contracts", "contract",
    "Framework agreement with ACME Corp. for IT services", "msa-acme.txt",
    "MASTER SERVICE AGREEMENT\nbetween UIM and ACME Corp.\n\n1. Scope ...", ["acme", "it-services"], "internal",
    "2027-12-31");
  ports.documents.transition(t, DocumentId("msa-acme"), DocumentAction.activate, editor);
  // a second version, checked in as a major version
  ports.documents.checkOut(t, DocumentId("msa-acme"), editor);
  ports.documents.setContent(t, DocumentId("msa-acme"), ContentInput("msa-acme.txt",
      text("MASTER SERVICE AGREEMENT\nbetween UIM and ACME Corp.\n\n1. Scope (amended 2026) ..."), "demo"), editor);
  ports.documents.checkIn(t, DocumentId("msa-acme"), CheckInInput(true, "Amendment 2026: extended scope"), editor);
  r.versions++;

  document("nda-globex", "NDA Globex", "nda", "contract", "Mutual non-disclosure agreement with Globex",
    "nda-globex.txt", "MUTUAL NON-DISCLOSURE AGREEMENT\n...", ["globex", "nda"], "confidential", "2026-12-31");
  ports.documents.transition(t, DocumentId("nda-globex"), DocumentAction.activate, editor);

  document("travel-policy", "Travel Policy", "policies", "policy", "Rules for business travel and expenses",
    "travel-policy.md", "# Travel Policy\n\nBook economy class for flights under 6 hours.", ["travel", "expenses"]);
  ports.documents.transition(t, DocumentId("travel-policy"), DocumentAction.activate, editor);

  document("spec-portal", "Customer Portal Specification", "engineering", "specification",
    "Functional specification of the customer portal", "spec-portal.md",
    "# Customer Portal\n\n## Requirements\n- Login\n- Orders", ["portal", "requirements"]);
  // checked out by the editor (a working copy)
  ports.documents.checkOut(t, DocumentId("spec-portal"), editor);

  document("policy-2019", "Home Office Policy 2019", "archive", "policy", "Superseded by the hybrid work policy",
    "home-office-2019.txt", "Home office is allowed one day per week.", ["home-office"]);
  ports.documents.transition(t, DocumentId("policy-2019"), DocumentAction.archive, manager);

  void permission(string id, string folderId, string documentId, string type, string principal, string level,
    string description) {
    PermissionInput i;
    i.repositoryId = "corporate";
    i.folderId = folderId;
    i.documentId = documentId;
    i.principalType = type;
    i.principalId = principal;
    i.level = level;
    i.description = description;
    ports.permissions.create(createCommand(t, manager, id, i));
    r.permissions++;
  }

  permission("legal-team", "legal", "", "role", "Manage", "all", "Managers maintain the legal documents");
  permission("nda-reader", "", "nda-globex", "user", "eli.editor", "write", "The editor maintains the NDA");
  permission("policies-all", "policies", "", "everyone", "", "read", "Every employee reads the policies");
  return r;
}
