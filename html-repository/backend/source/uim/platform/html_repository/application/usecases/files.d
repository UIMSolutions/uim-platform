/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The static files of application versions (IManageAppFiles): upload
/// (create or replace by path), ZIP archives, move / replace, download and
/// delete. Metadata goes to the AppFile repository, the bytes to the file
/// content store under the id of the file. Only draft versions change.
///
/// Rights: Read lists and downloads, Deploy changes. Limits: maxFileBytes per
/// file, maxArchiveBytes per archive, the size limit of the app host and
/// maxTenantFileBytes per tenant (policy).
module uim.platform.html_repository.application.usecases.files;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Most entries of one ZIP archive.
enum size_t maxArchiveEntries = 10_000;

class ManageAppFilesUseCase : HtmlRepositoryInteractor, IManageAppFiles {
  protected IFileContentStore contents;

  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy, IFileContentStore contents) {
    super(repos, clock, audit, unitOfWork, policy);
    enforce(contents !is null, "ManageAppFilesUseCase needs a file content store");
    this.contents = contents;
  }

  AppFile upload(UploadFileRequest r) {
    r.caller.require(deployScope);
    auto ver = editableVersion(r.tenantId, r.versionId);
    AppFile f;
    bool replaced;
    batch(() {
      f = store(r.tenantId, r.caller.user, ver, normalizeFilePath(r.path), r.contentType, r.content, replaced);
      refreshVersionFacts(r.tenantId, ver.id, r.caller.user);
    });
    auto data = auditData(f);
    data["replaced"] = replaced;
    emit("file.uploaded", r.tenantId, r.caller.user, f.id.value, data);
    return f;
  }

  ArchiveResult uploadArchive(UploadArchiveRequest r) @trusted {
    import std.zip : ZipArchive;

    r.caller.require(deployScope);
    auto ver = editableVersion(r.tenantId, r.versionId);
    if (policy.maxArchiveBytes > 0 && cast(long) r.content.length > policy.maxArchiveBytes)
      throw HtmlRepositoryException.ruleViolation("rule.fileTooLarge", r.content.length.to!string,
        policy.maxArchiveBytes.to!string);
    ZipArchive zip;
    try
      zip = new ZipArchive(cast(void[]) r.content.dup);
    catch (Exception)
      throw HtmlRepositoryException.invalid("error.archive");

    // the files (no folders), their normalized paths and the root to strip
    string[] names;
    foreach (name, member; zip.directory)
      if (!name.endsWith("/") && !name.startsWith("__MACOSX/") && baseFileName(name) != ".DS_Store")
        names ~= name;
    if (names.length == 0)
      throw HtmlRepositoryException.invalid("error.archiveEmpty");
    if (names.length > maxArchiveEntries)
      throw HtmlRepositoryException.ruleViolation("rule.fileTooLarge", names.length.to!string, maxArchiveEntries.to!string);
    names.sort();
    ArchiveResult result;
    auto root = normalizeFilePath(r.root);
    if (root.length == 0)
      root = commonRoot(names.map!(n => normalizeFilePath(n)).array);
    result.strippedRoot = root;

    long expanded;
    foreach (n; names)
      expanded += zip.directory[n].expandedSize;
    if (policy.maxArchiveBytes > 0 && expanded > policy.maxArchiveBytes)
      throw HtmlRepositoryException.ruleViolation("rule.fileTooLarge", expanded.to!string, policy.maxArchiveBytes.to!string);

    // expand first (std.zip is @system), then store in one unit of work
    string[] paths;
    ubyte[][] contents;
    foreach (n; names) {
      auto path = normalizeFilePath(n);
      if (root.length) {
        if (!path.startsWith(root ~ "/"))
          continue;
        path = path[root.length + 1 .. $];
      }
      paths ~= path;
      contents ~= (() @trusted => cast(ubyte[]) zip.expand(zip.directory[n]))();
    }

    // check paths and limits once for the whole archive: nothing is stored if
    // it does not fit, and the tenant's files are not read again per entry
    AppFile[string] existing;
    foreach (f; repos.files.findByReference(r.tenantId, "versionId", ver.id.value))
      existing[f.path] = f;
    long[string] sizes;
    foreach (i, path; paths) {
      requireFilePath(path);
      requireFileSize(contents[i].length);
      sizes[path] = contents[i].length;
    }
    long growth;
    foreach (path, size; sizes)
      growth += size - (path in existing ? existing[path].size : 0);
    requireRoom(r.tenantId, ver, growth);

    batch(() {
      foreach (i, path; paths) {
        auto data = contents[i];
        auto known = path in existing;
        auto replaced = known !is null;
        existing[path] = write(r.tenantId, r.caller.user, ver, path, "", data, replaced ? *known : AppFile.init);
        result.files++;
        result.bytes += data.length;
        if (replaced)
          result.replaced++;
      }
      refreshVersionFacts(r.tenantId, ver.id, r.caller.user);
    });
    emit("file.archiveUploaded", r.tenantId, r.caller.user, ver.id.value, Json([
        "name": Json(ver.versionCode), "appId": Json(ver.appId.value), "files": Json(result.files),
        "replaced": Json(result.replaced), "bytes": Json(result.bytes), "root": Json(root)
      ]));
    return result;
  }

  AppFile update(UpdateFileRequest r) {
    r.caller.require(deployScope);
    auto f = get(r.tenantId, AppFileId(r.id), r.caller);
    auto ver = editableVersion(r.tenantId, f.versionId.value);
    string[] fields;
    if (r.path.isSet && normalizeFilePath(r.path.value) != f.path) {
      auto path = normalizeFilePath(r.path.value);
      requireFilePath(path);
      if (!repos.files.findByPath(r.tenantId, ver.id, path).isNull)
        throw HtmlRepositoryException.exists("file", path);
      f.path = path;
      if (!r.contentType.isSet)
        f.contentType = contentTypeOf(path);
      fields ~= "path";
    }
    if (r.contentType.isSet && r.contentType.value.strip.length && r.contentType.value.strip != f.contentType) {
      f.contentType = r.contentType.value.strip;
      fields ~= "contentType";
    }
    const(ubyte)[] content;
    if (r.content.isSet) {
      content = r.content.value;
      requireSize(r.tenantId, ver, cast(long) content.length - f.size, content.length);
      auto checksum = sha256Hex(content);
      if (checksum != f.sha256) {
        f.size = content.length;
        f.sha256 = checksum;
        fields ~= "content";
      }
    }
    if (fields.length == 0)
      return f;
    f.validate();
    stampUpdated(f, r.caller.user, now);
    batch(() {
      if (fields.canFind("content"))
        contents.write(r.tenantId, f.id.value, content);
      repos.files.save(f);
      refreshVersionFacts(r.tenantId, ver.id, r.caller.user);
    });
    auto data = auditData(f);
    data["fields"] = fields.join(",");
    emit("file.updated", r.tenantId, r.caller.user, f.id.value, data);
    return f;
  }

  AppFile get(TenantId t, AppFileId id, const Caller caller) {
    caller.require(readScope);
    return required(repos.files.findById(t, id), "file", id.value);
  }

  AppFile[] list(TenantId t, const Caller caller, string versionId = "") {
    caller.require(readScope);
    auto files = versionId.length ? repos.files.findByReference(t, "versionId", versionId) : repos.files.findAll(t);
    files.sort!((a, b) => a.path < b.path);
    return files;
  }

  FileDownload download(TenantId t, AppFileId id, const Caller caller) {
    FileDownload d;
    d.file = get(t, id, caller);
    d.content = contents.read(t, id.value);
    if (d.content is null && d.file.size > 0)
      throw HtmlRepositoryException.notFound("file", id.value);
    return d;
  }

  void remove(TenantId t, AppFileId id, const Caller caller) {
    caller.require(deployScope);
    auto f = get(t, id, caller);
    editableVersion(t, f.versionId.value);
    batch(() {
      repos.files.removeById(t, id);
      refreshVersionFacts(t, f.versionId, caller.user);
    });
    contents.remove(t, id.value);
    emit("file.deleted", t, caller.user, id.value, auditData(f));
  }

  FileUsage usage(TenantId t, const Caller caller) {
    caller.require(readScope);
    FileUsage u;
    u.files = repos.files.countAll(t);
    u.bytes = repos.files.totalBytes(t);
    u.maxFileBytes = policy.maxFileBytes;
    u.maxTenantBytes = policy.maxTenantFileBytes;
    return u;
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  /// Store one file of a draft version (create or replace by path); content first:
  /// metadata never points to missing bytes.
  protected AppFile store(TenantId t, UserId actor, const AppVersion ver, string path, string contentType,
    const(ubyte)[] content, out bool replaced) {
    requireFilePath(path);
    auto existing = repos.files.findByPath(t, ver.id, path);
    replaced = !existing.isNull;
    requireSize(t, ver, cast(long) content.length - (replaced ? existing.size : 0), content.length);
    return write(t, actor, ver, path, contentType, content, existing);
  }

  /// Write a checked file; existing = the file at the path (AppFile.init: a new one).
  protected AppFile write(TenantId t, UserId actor, const AppVersion ver, string path, string contentType,
    const(ubyte)[] content, AppFile existing) {
    auto replaced = !existing.isNull;
    AppFile f;
    if (replaced) {
      f = existing;
      stampUpdated(f, actor, now);
    } else {
      stampCreated!(AppFile, AppFileId)(f, t, actor, newResourceId(), nextTime);
      f.appId = ver.appId;
      f.versionId = ver.id;
      f.appHostId = ver.appHostId;
      f.path = path;
    }
    auto type = contentType.strip;
    f.contentType = type.length && type != "application/octet-stream" ? type : contentTypeOf(path);
    f.size = content.length;
    f.sha256 = sha256Hex(content);
    f.validate();
    contents.write(t, f.id.value, content);
    try
      repos.files.save(f);
    catch (Exception e) {
      if (!replaced)
        contents.remove(t, f.id.value);
      throw e;
    }
    return f;
  }

  /// The limits: the file itself, the host's size limit and the tenant's content.
  protected void requireSize(TenantId t, const AppVersion ver, long growth, size_t size) {
    requireFileSize(size);
    requireRoom(t, ver, growth);
  }

  protected void requireFileSize(size_t size) {
    if (policy.maxFileBytes > 0 && cast(long) size > policy.maxFileBytes)
      throw HtmlRepositoryException.ruleViolation("rule.fileTooLarge", size.to!string, policy.maxFileBytes.to!string);
  }

  protected void requireRoom(TenantId t, const AppVersion ver, long growth) {
    if (growth <= 0)
      return;
    auto host = repos.hosts.findById(t, ver.appHostId);
    if (!host.isNull && repos.files.bytesByReference(t, "appHostId", host.id.value) + growth > host.sizeLimitBytes)
      throw HtmlRepositoryException.ruleViolation("rule.hostSizeLimit", host.name, host.sizeLimitMb.to!string);
    if (policy.maxTenantFileBytes > 0 && repos.files.totalBytes(t) + growth > policy.maxTenantFileBytes)
      throw HtmlRepositoryException.ruleViolation("rule.quotaFileBytes", t.value, policy.maxTenantFileBytes.to!string);
  }

  protected static Json auditData(const AppFile f) {
    return Json(["name": Json(f.path), "appId": Json(f.appId.value), "versionId": Json(f.versionId.value),
      "size": Json(f.size), "contentType": Json(f.contentType)]);
  }
}

/// The single top folder all paths share ("" if they do not, or a file lies
/// in the root): "dist/index.html", "dist/a.js" → "dist".
string commonRoot(const string[] paths) pure {
  string root;
  foreach (p; paths) {
    auto slash = p.indexOf('/');
    if (slash <= 0)
      return "";
    auto top = p[0 .. slash];
    if (root.length == 0)
      root = top;
    else if (root != top)
      return "";
  }
  return root;
}

///
unittest {
  assert(commonRoot(["dist/index.html", "dist/css/a.css"]) == "dist");
  assert(commonRoot(["index.html", "dist/a.js"]) == "" && commonRoot(["a/x", "b/y"]) == "" && commonRoot([]) == "");
}
