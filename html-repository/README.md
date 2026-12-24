# HTML5 Application Repository Service

Stores, versions and serves the static content (HTML, JavaScript, CSS, images, i18n files) of HTML5 applications such as SAP Fiori apps. Part of the UIM platform, modelled on SAP HTML5 Application Repository Service.

An **app host** is a storage container with a size limit. An **application** lives on a host and has **versions** with semantic version codes. Files or a ZIP archive go into a **draft** version. A **deploy** makes the version active in one atomic step, and the content is then served with ETags, cache headers and a fallback for single page applications. **Routes** map path prefixes such as `/orders` to applications. Every deploy, rollback and undeploy is recorded in the **deployment history**.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, the content delivery, a built-in JWT login, a tabler.io web interface and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```text
html-repository/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by HTML_REPOSITORY_* variables and VCAP_SERVICES)
│   ├── docs/                repository rules (version life cycle, deploy, routes, content delivery)
│   ├── source/uim/platform/html_repository/
│   │   ├── domain/          entities, path and version types, enumerations, state machine, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, file contents, cache, clock)
│   │   ├── application/     use cases, application services (statistics, notifications, search, demo data), DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB), file stores, content cache
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, files, content, auth and health controllers, web UI, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   ├── views/               Diet templates of the web interface
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
└── k8s/                     Kubernetes manifests (secret.example.yaml is a template)
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/html-repository.md](backend/docs/html-repository.md) for the repository rules.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

HTML_REPOSITORY_JWT_SECRET=$(openssl rand -base64 48) HTML_REPOSITORY_ADMIN_PASSWORD='change me now' \
  ./build/uim-html-repository-platform-service
# http://localhost:8097/app/index.html  (Fiori, user admin)   http://localhost:8097/ui  (tabler.io)
```

Run the dub commands one after the other: parallel builds share the dub cache and get in each other's way. "Create demo content" on the overview adds three app hosts, five applications and three routes.

With `HTML_REPOSITORY_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-html-repository-cli seed
./build/uim-html-repository-cli apps
./build/uim-html-repository-cli upload orders-1-2-0-rc-1 ./dist.zip      # a ZIP is extracted into the draft
./build/uim-html-repository-cli deploy orders orders-1-2-0-rc-1 --message="new object page"
./build/uim-html-repository-cli resolve /orders/index.html --lang=de     # exit code 1 if nothing answers
curl http://localhost:8097/api/v1/html-repository/content/launchpad/      # a public application
```

## Features

- **App hosts**: plan `app-host` (holds content, size limit in MB) or `app-runtime` (a consumer without own content). Uploads, copies and deploys that would exceed the limit are refused. Suspending a host stops the delivery and the deploys of its applications. A host with applications cannot be deleted.
- **Applications**: a unique technical name (part of the content URL), title, description, cloud service, labels and visibility. **Private** content needs a login with Read. **Public** content is served to everybody. A deployed application cannot be deleted. Deleting one removes its versions and files.
- **Versions**: `draft → active → deprecated → archived`. Only drafts are editable. Released versions are immutable: to change one, **copy** it into a new draft. Archived versions are final, and the housekeeping removes them after `versionRetentionDays`.
- **Files**: single files or ZIP archives (the common top folder such as `dist/` is stripped; folders, `__MACOSX` and `.DS_Store` are skipped). The content type is derived from the extension. Each file keeps its size and SHA-256 hash. There are limits per file (`maxFileBytes`), per archive (`maxArchiveBytes`) and per tenant (`maxTenantFileBytes`).
- **Deploy**: an atomic switch of the active version. It needs the entry point (index.html) in the version and room on an active host. Deploying a deprecated version is a **rollback**. An **undeploy** stops the delivery. Failed attempts are recorded with their reason.
- **Routes**: a source path prefix, the application, a target path, authentication (`xsuaa`, `basic`, or `none` for anonymous), Cache-Control, CSRF protection, priority and an enabled flag. The longest source wins, then the priority. The route tester shows which application, version and file answer a path.
- **Content delivery**: `GET/HEAD /api/v1/html-repository/content/<app>/<path>` and `/serve/<path>` (through the routes). Responses carry a strong ETag (`If-None-Match` answers 304) and Cache-Control (no-cache for HTML, five minutes for assets, or the route's value). Paths without an extension fall back to the entry point. An LRU **content cache** in memory keeps hot files. Released versions never change, so the cache cannot serve stale content.
- **Header**: central search (applications, versions, app hosts, routes and files; users, roles and tenants for administrators), notifications (suspended or almost full hosts, failed deployments, routes without a deployed application, quotas, locked users, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.
- **File storage** (`/ui/files`): browse the files of a version, upload several files or ZIP archives, create drafts (empty or as a copy), move, replace, download and delete files, archive and delete versions. The bytes live in memory, on the file system or in MongoDB (`fileStore`).
- **Administration**: users (create, lock, unlock, roles), roles (scopes), tenants and the audit log.
- **Web interface (tabler.io + htmx)** under `/ui`, rendered on the server from the Diet templates in `backend/views/`: a dashboard, app hosts (create, suspend, resume, delete), applications (create, delete) with a detail panel (versions, files, deployments, deploy, undeploy, upload into drafts), the file storage, routes with the route tester, the deployment history, users, a roles & rights matrix, the audit log and the profile. The left navigation and the right side panel collapse (Alt+[ and Alt+], on German keyboards the same keys: Alt+Ü and Alt++). The interface is in English and German.

## Permissions

| Scope | Allows | Built-in role |
| --- | --- | --- |
| Read | read hosts, applications, versions, routes, deployments and key figures; download files; private content | Viewer |
| Deploy | create applications and draft versions, upload, copy, archive, deploy, roll back, undeploy (includes Read) | Developer |
| Manage | maintain app hosts and routes, suspend hosts, purge the content cache, demo content, housekeeping (includes Deploy) | ContentAdministrator |
| Admin | users, roles, audit log and tenants | Administrator |

The same scopes and roles are defined for XSUAA in `approuter/xs-security.json` (role collections `HtmlRepositoryViewer`, `HtmlRepositoryDeveloper`, `HtmlRepositoryContentAdministrator`, `HtmlRepositoryAdministrator`). In the web interface, administrators maintain roles in the rights matrix (implied rights follow automatically).

## Multi tenancy

Every tenant has its own app hosts, applications, versions, files, routes, users and roles, and its own share of the content cache. The tenant comes from the token (the `zid` claim with XSUAA), never from a header or a parameter. Anonymous content requests name the tenant in the path (`/tenants/<tenant>/content/…`) or use the default tenant. The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a plan and a first administrator, suspends them (no sign-in, tokens stop working) and offboards them (all data and stored content are removed).

| Plan | App hosts | Applications | Users |
| --- | --- | --- | --- |
| free | 1 | 5 | 5 |
| standard | 20 | 500 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant. `xs-security.json` keeps `tenant-mode: dedicated`, like the other services of the platform; tenants are separated by the registry of the service.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- Without `jwtSecret` the service uses a random secret per start: tokens end with the process and do not work across instances. Set the secret (at least 32 characters) and the first administrator's password through the environment or the `html-repository-config` service, never in `default.json`.
- Content is served with `X-Content-Type-Options: nosniff`. File paths are normalized: no `..`, no absolute paths, no backslashes.
- Every change is recorded in the audit log.

## API

REST under `/api/v1/html-repository`. Every call goes through the OData engine, so validation and authorization are the same. Lists take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path |
| --- | --- |
| GET/POST/PUT/PATCH/DELETE | `/app-hosts`, `/apps`, `/versions`, `/files`, `/routes`, `/tenants`, `/users`, `/roles` |
| GET | `/deployments`, `/logs` (read only) |
| GET | `/app-hosts/{id}/apps`, `/apps/{id}/versions`, `/apps/{id}/deployments`, `/apps/{id}/routes`, `/versions/{id}/files` |
| POST | `/app-hosts/{id}/suspend`, `/app-hosts/{id}/resume` |
| POST | `/apps/{id}/deploy` `{versionId, message?}`, `/apps/{id}/undeploy` |
| POST | `/versions/{id}/archive`, `/versions/{id}/copy` `{versionCode}` |
| POST | `/versions/{id}/files` (multipart field `file`, `path?`), `/versions/{id}/archive` (ZIP, `root?`) |
| GET | `/files/{id}/content[?inline=true]`, `/files/usage` |
| GET | `/routes/resolve?path=…`, `/cache`; POST `/cache/purge` |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta` |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` |

Content: `GET`/`HEAD` `/content/<app>/<path>`, `/serve/<path>` (routes), and the same under `/tenants/<tenant>/…`.

OData v4 under `/odata/v4/html-repository`: the sets AppHosts, Apps, AppVersions, AppFiles, AppRoutes, Deployments (read only), Tenants, Users, Roles and LogEntries, the singleton Statistics and the actions SuspendHost, ResumeHost, DeployApp, UndeployApp, ArchiveVersion, CopyVersion, ResolveRoute, PurgeContentCache, RunHousekeeping, UnlockUser, PurgeLogs and SeedDemoData.

Behind the approuter: `/content/…` (login with Read) and `/public/…` (anonymous; the backend serves only public applications and routes with authentication `none`).

Web interface: `/ui` (login `/ui/login`). Sessions use an HttpOnly SameSite=Strict cookie with the token of the built-in login, or the Authorization header behind the approuter. Every POST checks a CSRF token.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win: `backend/config/default.json`, then `HTML_REPOSITORY_<KEY>` environment variables (`jwtSecret` → `HTML_REPOSITORY_JWT_SECRET`), then `VCAP_SERVICES` (the service `html-repository-config`, XSUAA, MongoDB).

| Key | Default | |
| --- | --- | --- |
| port | 8097 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| versionRetentionDays, deploymentRetentionDays, logRetentionDays | 30, 365, 30 | housekeeping of archived versions, deployment records and the audit log |
| fileStore, fileDirectory | auto, data/files | file contents: auto (memory with storage memory, mongodb with storage mongodb, else filesystem), memory, filesystem, mongodb |
| maxFileBytes, maxArchiveBytes, maxTenantFileBytes | 16 MiB, 64 MiB, 1 GiB | upload limits (0 = unlimited) |
| contentCacheBytes, contentCacheEntryBytes | 64 MiB, 2 MiB | the in-memory content cache (0 = off) and its largest entry |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |
| webPath | /ui | the tabler.io web interface (empty = off) |
| tlsCertificateFile, tlsKeyFile | | PEM files; with both the server speaks HTTPS instead of HTTP |
| secureCookies | false | mark the web session cookies `Secure` (set behind an HTTPS proxy; always on with a TLS certificate) |

**Upgrading with storage `mongodb`:** `fileStore` `auto` used to keep the contents in `fileDirectory`, now it uses MongoDB. Existing files are not copied. If they are on a persistent volume, set `HTML_REPOSITORY_FILE_STORE=filesystem`, or upload them again.

## Tests

- Backend: `dub test --compiler=dmd` in `backend/` (unit tests and the end-to-end flows in `tests/`, on memory, file and SQLite storage; MongoDB with `HTML_REPOSITORY_TEST_MONGO_URI`).
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-html-repository_3.0.0.mtar`. Create the MongoDB service first and set the JWT secret (see the comments in `mta.yaml`). For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f backend/Dockerfile -t uim-html-repository-platform-service .`. The image uses SQLite and the file store on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see LICENSE in the repository root.
