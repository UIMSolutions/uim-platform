/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage:
///
///   GET  {base}/files[?folder=]   POST {base}/files (multipart)
///   GET  {base}/files/:id         POST {base}/files/:id
///   GET  {base}/files/:id/content POST {base}/files/:id/delete
module uim.platform.kyma.presentation.web.files;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class FilePages : WebController {
  this(WebContext context) {
    super(context);
  }

  override void registerRoutes(URLRouter router) {
    auto path = base ~ "/files";
    router.get(path, &list);
    router.post(path, &upload);
    router.get(path ~ "/:id", &show);
    router.post(path ~ "/:id", &save);
    router.get(path ~ "/:id/content", &download);
    router.post(path ~ "/:id/delete", &remove);
  }

  protected void place(WebPage page) {
    page.active = "files";
    page.help = "help_files";
  }

  void list(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    place(page);
    page.title = page.t("files");
    auto caller = page.identity.caller;
    auto all = ports.files.list(caller);
    auto folders = all.map!(f => f.folder).filter!(f => f.length > 0).array.sort.uniq.array;
    auto folder = normalizeFolder(req.query.get("folder", ""));
    // a folder includes its subfolders
    auto items = all.filter!(f => folder.length == 0 || f.folder == folder || f.folder.startsWith(folder ~ "/")).array;
    if (wantsPart(req))
      return res.render!("files_table.dt", page, items);
    auto usage = ports.files.usage(caller);
    auto maxBytes = ports.files.maxFileBytes;
    res.render!("files.dt", page, items, folders, folder, usage, maxBytes);
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    StoredFile file;
    int status;
    auto refused = attempt(page, status, () { file = receiveUpload(req, page.identity.caller, ports.files); });
    if (refused.length > 0)
      return back(req, res, base ~ "/files", "danger", refused);
    back(req, res, base ~ "/files" ~ (file.folder.length > 0 ? "?folder=" ~ page.url(file.folder) : ""), "success",
      page.t("fileStored", file.name));
  }

  void show(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    StoredFile file;
    int status;
    if (attempt(page, status, () { file = ports.files.get(page.identity.caller, idOf!StoredFileId(req.params["id"])); }).length > 0)
      return problem(res, page, 404, "objectGone");
    FileSpec spec;
    assignMatching(spec, file);
    showFile(res, page, file, spec);
  }

  protected void showFile(HTTPServerResponse res, WebPage page, StoredFile file, FileSpec spec) {
    place(page);
    page.title = file.name;
    ObjectView view;
    view.kind = page.typeText("file");
    view.self = page.objectUrl("files", idText(file.id));
    view.listUrl = page.listUrl("files");
    view.listLabel = page.t("files");
    view.editable = page.can(developerScope);
    view.downloadUrl = view.self ~ "/content";
    auto off = !view.editable;
    view.fields = [
      FieldView("name", page.t("field_name"), value: spec.name, required: true, disabled: off),
      FieldView("folder", page.t("folder"), value: spec.folder, hint: page.t("folderHint"), disabled: off),
      FieldView("description", page.t("description"), "area", value: spec.description, disabled: off)
    ];
    view.facts = [
      FactView(page.t("size"), CellView("text", WebPage.size(file.sizeBytes))),
      FactView(page.t("colType"), CellView("text", file.mimeType)),
      FactView("SHA-256", CellView("text", file.sha256))
    ] ~ history(page, file);
    if (view.editable)
      view.confirmDelete = page.t("confirmDeleteEntry", file.name);
    showObject(res, page, view);
  }

  void save(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null || !allowed(res, page, page.can(developerScope)))
      return;
    auto id = idOf!StoredFileId(req.params["id"]);
    auto spec = FileSpec(posted(req, "name"), posted(req, "folder"), posted(req, "description"));
    int status;
    auto refused = attempt(page, status, () { ports.files.update(page.identity.caller, id, spec); });
    if (refused.length == 0)
      return back(req, res, page.objectUrl("files", idText(id)), "success", page.t("saved"));
    if (status == 404)
      return problem(res, page, 404, "objectGone");
    page.flashKind = "danger";
    page.flash = refused;
    res.statusCode = status;
    showFile(res, page, ports.files.get(page.identity.caller, id), spec);
  }

  void download(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOf(req, res);
    if (page is null)
      return;
    auto id = idOf!StoredFileId(req.params["id"]);
    StoredFile file;
    immutable(ubyte)[] content;
    int status;
    auto refused = attempt(page, status, () {
      file = ports.files.get(page.identity.caller, id);
      content = ports.files.content(page.identity.caller, id);
    });
    if (refused.length > 0)
      return problem(res, page, 404, "objectGone");
    writeAttachment(res, file, content);
  }

  void remove(HTTPServerRequest req, HTTPServerResponse res) {
    auto page = pageOfChange(req, res);
    if (page is null)
      return;
    int status;
    auto refused = attempt(page, status, () { ports.files.remove(page.identity.caller, idOf!StoredFileId(req.params["id"])); });
    back(req, res, page.listUrl("files"), refused.length > 0 ? "danger" : "success",
      refused.length > 0 ? refused : page.t("deleted", page.typeText("file")));
  }
}
