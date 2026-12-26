/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage of the tenant:
///
///   GET    /api/v1/files[?folder=…]    → items, count, usedBytes, limitBytes, maxFileBytes
///   POST   /api/v1/files               multipart/form-data: file, folder?, description?
///   GET    /api/v1/files/:id           metadata
///   GET    /api/v1/files/:id/content   the bytes, always as attachment
///   PATCH  /api/v1/files/:id           {name, folder, description}
///   DELETE /api/v1/files/:id
///
/// Reading needs KymaViewer, changes KymaDeveloper.
module uim.platform.kyma.presentation.http.controllers.files;

import vibe.http.router : URLRouter;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

class FileController {
  protected SecurityGate gate;
  protected IManageFilesUseCase files;

  this(SecurityGate gate, IManageFilesUseCase files) {
    this.gate = gate;
    this.files = files;
  }

  void registerRoutes(URLRouter router, string prefix = "/api/v1") {
    auto base = prefix ~ "/files";
    router.get(base, (req, res) => respond(res, () {
      auto caller = gate.identify(req).caller;
      auto all = files.list(caller);
      if ("folder" in req.query) {
        auto folder = normalizeFolder(req.query["folder"]);
        all = all.filter!(f => f.folder == folder).array;
      }
      auto usage = files.usage(caller);
      writeJson(res, 200, itemsJson(all.map!(f => fileJson(f)).array)
        .set("usedBytes", usage.bytes).set("limitBytes", usage.limitBytes).set("maxFileBytes", files.maxFileBytes));
    }));
    router.post(base, (req, res) => respond(res, () {
      auto file = receiveUpload(req, gate.identify(req).caller, files);
      res.headers["Location"] = base ~ "/" ~ idText(file.id);
      writeJson(res, 201, fileJson(file));
    }));
    router.get(base ~ "/:id", (req, res) => respond(res, () {
      writeJson(res, 200, fileJson(files.get(gate.identify(req).caller, idOf!StoredFileId(req.params["id"]))));
    }));
    router.get(base ~ "/:id/content", (req, res) => respond(res, () {
      auto caller = gate.identify(req).caller;
      auto id = idOf!StoredFileId(req.params["id"]);
      writeAttachment(res, files.get(caller, id), files.content(caller, id));
    }));
    router.patch(base ~ "/:id", (req, res) => respond(res, () {
      auto caller = gate.identify(req).caller;
      auto id = idOf!StoredFileId(req.params["id"]);
      FileSpec current;
      assignMatching(current, files.get(caller, id));
      writeJson(res, 200, fileJson(files.update(caller, id, decodeBody!FileSpec(jsonBody(req), current))));
    }));
    router.delete_(base ~ "/:id", (req, res) => respond(res, () {
      files.remove(gate.identify(req).caller, idOf!StoredFileId(req.params["id"]));
      writeNothing(res);
    }));
  }

  protected static Json fileJson(StoredFile file) {
    return encode(file, true).set("path", file.path);
  }
}
