# Document Management Service (DMS integration)

Document management for the UIM platform, modelled on SAP Document Management Service.

- **Repositories** hold the content. The service either manages them itself or connects them through CMIS (SharePoint, Google Workspace, OpenText, SAP S/4HANA DMS and other CMIS systems).
- **Folders** form a tree in each repository.
- **Documents** carry the content, with check-out / check-in, minor and major versions, confidentiality, validity and a lifecycle.
- **Permissions** decide who may see and change confidential content.

The parts of the module:

- **Backend**: D, vibe.d 0.10.7 and uim-framework, in a hexagonal architecture. It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5, in English and German.
- **Web console** (`/ui`): tabler.io and htmx, rendered by the backend, in English and German.
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
dms-integration/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by DMS_INTEGRATION_* variables and VCAP_SERVICES)
│   ├── views/               Diet templates of the web console
│   ├── source/uim/platform/dms_integration/
│   │   ├── domain/          entities (ContentRepository, Folder, Document, DocumentVersion, Permission,
│   │   │                    tenants, users, roles, log), enumerations, lifecycle and repository checks,
│   │   │                    messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, storages)
│   │   ├── application/     use cases, application services (document access, housekeeping, statistics,
│   │   │                    notifications, search, demo data), DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB), file storage
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), tenancy, i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, web console, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows on memory, file and SQLite storage
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
└── k8s/                     Kubernetes manifests
```

## Features

- **Repositories**: managed by the service, or connected to SharePoint, Google Workspace, OpenText, SAP S/4HANA DMS or another CMIS system.
  - A connected repository needs an https address, a CMIS version (1.0 or 1.1) and a technical user. The type is fixed after creation.
  - **Check** validates the configuration. Housekeeping rechecks connected repositories when they are due (`repositoryCheckSeconds`).
  - Each repository can restrict uploads by **capacity** and **allowed MIME types**, and switch versioning, encryption and full-text search on or off.
  - The **default** repository takes new documents that name no repository. There is always exactly one.
  - A repository in *maintenance* or *inactive* is read-only. A repository that still holds folders or documents cannot be deleted.
- **Folders**: a tree of up to 32 levels with a derived path (`/Legal/Contracts`).
  - Names are unique within the parent folder. Moving a folder into its own subtree is rejected.
  - A folder can be deleted only when it is empty. System folders can only be changed by administrators.
  - Permissions are inherited down the tree. A folder with *inherit permissions* off stops the inheritance.
- **Documents** in a folder (names are unique per folder), with a type, confidentiality, language, tags, an external id and validity dates.
  - **Upload** sets the content. Without a check-out, every upload in a versioned repository is a new minor version: 1.0, then 1.1, 1.2, …
  - **Check out** locks the document for one user, and uploads then change the working copy.
    - **Check in** freezes the working copy as a new minor version (x.y+1) or major version (x+1.0), with a comment.
    - **Cancel** restores the last version.
    - Managers can cancel the check-out of another user.
  - Lifecycle: **draft → active → obsolete**.
    - **Archive** makes a document read-only and **restore** brings it back.
    - Activating needs content and no open check-out.
    - Documents past their *valid to* date become obsolete in housekeeping.
  - **Versions** are read-only snapshots. Each one can be downloaded.
  - Deleting a document also removes its versions, permissions and content files.
- **Permissions** (access control entries) grant a level to a principal on a repository, folder or document.
  - Levels: read < write < delete < all.
  - Principals: a user, a group, a role (or a scope such as `Write`), or everyone.
  - *Valid to* lets a permission expire; housekeeping then removes it. The target cannot be changed later.
  - **Confidential** and **strictly confidential** documents are visible only to their creator, to managers and to principals with a matching permission. They are also hidden from lists and search.
- **Overview**: key figures (each opens its filtered list), the quotas of the plan, checked-out documents and recently changed documents. From here you can create a new document, load demo content or run housekeeping.
- **Header**:
  - **Central search** over repositories, folders and the documents the caller may access (name, description, path, file name, tags). Administrators also find users, roles and tenants.
  - **Notifications** report:
    - failing repositories and repositories near their capacity;
    - expired documents, and documents that expire within `expiryWarningDays`;
    - your own long check-outs, and the long check-outs of others (for managers), after `staleCheckoutDays`;
    - quotas near their limit, locked users, failed logins, and recent changes by others.
  - **Help** opens on the topic of the current page.
- **User menu**: profile, settings (theme, density, start page, notification polling), language (English/Deutsch), password change and sign-out.
- **Identity and access**: built-in login (HS256 JWT, PBKDF2 passwords, lockout after failed attempts) or XSUAA (RS256) behind the approuter. It includes user and role management, a rights matrix and an audit log.

  | Scope | Allows | Built-in role |
  |---|---|---|
  | Read | see repositories, folders and accessible documents; download content and versions; the key figures | Viewer |
  | Write | create and change folders and documents; upload; check out / check in; activate and mark obsolete (includes Read) | Editor |
  | Manage | repositories and their checks; permissions; delete, archive and restore; cancel check-outs of others; demo content, housekeeping (includes Write) | Manager |
  | Admin | users, roles, audit log and tenants | Administrator |

- **Multi tenancy**: every tenant has its own repositories, folders, documents, files, users and roles.
  - The provider tenant onboards tenants, each with the built-in roles and a first administrator.
  - Suspending a tenant blocks all logins and access. Offboarding removes all of its data.
  - Tenants can override the limits of their plan:

  | Plan | Repositories | Documents | Users |
  |---|---|---|---|
  | free | 1 | 100 | 5 |
  | standard | 10 | 10,000 | 100 |
  | enterprise | unlimited | unlimited | unlimited |

## Web console (`/ui`)

A server-rendered console that runs next to the Fiori app and needs no Node build. Without a Fiori app, `/` opens it.

- **Pages**:
  - dashboard;
  - repositories (with check);
  - documents (filtered by status, with download, content upload and the lifecycle);
  - file storage;
  - for administrators: users, roles, the rights matrix and the audit log.
- **Sidebars**: the left one holds the navigation. The right one shows the user, their rights, the notifications and help. Both remember their state (`Alt+[`, `Alt+]`).
- **Security**: the token is kept in an HttpOnly, SameSite=Strict cookie, and every POST needs a CSRF token. Behind the approuter the `Authorization` header is used instead.
- Folders, permissions and tenants are maintained in the Fiori app or through the API.

## Content and file storage

- Document content and versions are stored as files under `documents/<document id>/`.
  - With `storage=memory` they stay in memory.
  - With any other storage they are on disk under `fileStorageDir/<tenant>/`.
- The general file storage (`/files`) keeps other files per tenant, optionally in a folder and linked to a document.
  - Read may list and download files. Write may upload files and delete their own. Admin may delete any file.
  - The console (`/ui/files`) searches while you type and takes several files at once, by drag and drop or the file picker.
  - Files that are document content can only be changed through their document.
- Uploads, downloads and deletions go to the audit log.

## Limits to know about

- Repository checks validate the configuration (address, https, CMIS version, technical user). They do not open a CMIS session to the remote system, and connected repositories do not synchronize content.
- Full-text search covers the metadata, not the content of the files.
- Several instances need MongoDB as shared storage. SQLite and the JSON file allow only one writer.

## Build and run

uim-framework `~main` currently builds with **dmd** only (ldc2 fails).

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

DMS_INTEGRATION_JWT_SECRET=$(openssl rand -base64 48) DMS_INTEGRATION_ADMIN_PASSWORD='change me now' \
  ./build/uim-dms-integration-platform-service
# Fiori app: http://localhost:8109/app/index.html  (user admin)
# Console:   http://localhost:8109/ui
```

Without `DMS_INTEGRATION_ADMIN_PASSWORD`, the first start generates a password and writes it to the log. With `DMS_INTEGRATION_AUTH_MODE=open`, the service runs without a login (development only).

```bash
./build/uim-dms-integration-cli seed --storage=sqlite                   # demo content in an empty tenant
./build/uim-dms-integration-cli documents --status=draft --storage=sqlite
./build/uim-dms-integration-cli check sharepoint --storage=sqlite       # exit code 1 if it fails
./build/uim-dms-integration-cli checkout spec-portal --storage=sqlite
./build/uim-dms-integration-cli upload spec-portal ./spec.md --storage=sqlite
./build/uim-dms-integration-cli checkin spec-portal --major --comment="Release" --storage=sqlite
./build/uim-dms-integration-cli download msa-acme --version=… --out=msa.txt --storage=sqlite
./build/uim-dms-integration-cli help
```

### Tests

| What | How |
|---|---|
| Backend | `dub test --compiler=dmd`; set `DMS_INTEGRATION_TEST_MONGO_URI` to include MongoDB |
| Frontend units | open `test/unit/unitTests.qunit.html` of the frontend (served statically, e.g. `npm test`) |
| Frontend journey (OPA5) | open `test/integration/opaTests.qunit.html` with the server in open mode and the demo content; it checks in `spec-portal` |

## API

REST under `/api/v1/dms-integration`. Every call goes through the OData engine, so validation and authorization are the same in all channels.

| Method | Path | |
|---|---|---|
| GET, POST, PUT, PATCH, DELETE | `/repositories`, `/folders`, `/documents`, `/permissions`, `/tenants`, `/users`, `/roles` | `$filter`, `$orderby`, `$top`, `$skip`, `$search` |
| GET | `/versions`, `/logs` | versions of documents (read-only), audit log |
| POST | `/repositories/{id}/check` | `{repositoryId, ok, status, message}` |
| GET | `/repositories/{id}/folders`, `…/documents`, `/folders/{id}/folders`, `…/documents` | content of a repository or folder |
| POST | `/documents/{id}/checkout`, `…/cancel-checkout`, `…/checkin` (`{major, comment}`) | |
| POST | `/documents/{id}/activate`, `…/obsolete`, `…/archive`, `…/restore` | |
| PUT, GET | `/documents/{id}/content` | upload (the body is the file, `?fileName=`) and download |
| GET | `/documents/{id}/versions`, `…/permissions`, `/versions/{id}/content` | |
| POST | `/housekeeping`, `/demo-data`, `/users/{id}/unlock`, `/logs/purge` | |
| GET, POST | `/files` | list (`?folder=&q=`, `q` searches name, folder, description and MIME type); upload: the body is the file, `?fileName=&folder=&documentId=&description=` |
| GET, DELETE | `/files/{id}`, GET `/files/{id}/content` | metadata, delete, download |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta` | |

OData v4 lives under `/odata/v4/dms-integration` (namespace `uim.dms`).

- **Entity sets**: Repositories, Folders, Documents, DocumentVersions (read-only), Permissions, Tenants, Users, Roles, LogEntries, plus the singleton Statistics.
- **Actions**: CheckRepository, CheckOutDocument, CancelCheckOut, CheckInDocument, ActivateDocument, ObsoleteDocument, ArchiveDocument, RestoreDocument, RunHousekeeping, SeedDemoData, UnlockUser, PurgeLogs.

Other endpoints:

- **Authentication**: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`.
- **Health**: `/health`.
- The language comes from `Accept-Language`, the tenant from the token.

## Configuration

Later sources win:

1. `backend/config/default.json`
2. environment variables: `DMS_INTEGRATION_` plus the key in upper snake case, e.g. `DMS_INTEGRATION_DEFAULT_LANGUAGE`
3. `VCAP_SERVICES`: the user-provided service `dms-integration-config`, XSUAA and MongoDB

| Key | Default | |
|---|---|---|
| port | 8109 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | open, jwt (built-in login), xsuaa |
| jwtSecret, adminUser, adminPassword | | token secret (≥ 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| repositoryCheckSeconds | 3600 | how often housekeeping rechecks a connected repository (60 s … 30 days) |
| staleCheckoutDays | 7 | check-outs older than this are reported in the notifications |
| expiryWarningDays | 30 | documents that expire within this time are reported |
| logRetentionDays | 30 | housekeeping of the audit log |
| housekeepingIntervalSeconds | 60 | 0 turns the worker off |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| webConsole | true | the console under `/ui` |
| fileStorageDir, maxFileBytes | data/files, 16777216 | root of the file and content storage, largest upload |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-dms-integration_3.0.0.mtar`.
  - The zone id (`zid`) in each token is the tenant, so set `defaultTenant` in the service `dms-integration-config` to the zone id of the provider subaccount.
  - The role collections are DmsViewer, DmsEditor, DmsManager and DmsAdministrator.
  - For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` there.
- **Containers**: run `docker build -t uim-platform/dms-integration .` from this folder (with Podman: `podman build -f Containerfile …`). The image uses SQLite on the volume `/data`.
- **Kubernetes**:
  1. Copy `k8s/secret.example.yaml` to `k8s/secret.yaml` and fill it in.
  2. Apply `configmap.yaml`, `secret.yaml`, `pvc.yaml`, `deployment.yaml` and `service.yaml` from `k8s/`.

  Do not apply the whole directory: that would also apply the example secret.

Architecture: [naf.md](naf.md) (NAF v4 views) and [uml.md](uml.md) (component, class and sequence diagrams).

## License

Apache 2.0, see [LICENSE](../LICENSE).
