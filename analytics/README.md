# Analytics Service

Data connections and analytic content for the UIM platform, modelled on SAP Analytics Cloud. Connections describe the source systems. Assets (stories, dashboards, models, planning views and datasets) are built on them and published to their audience.

- **Backend**: D, vibe.d 0.10.7 and uim-framework, in a hexagonal architecture. It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5, in English and German.
- **Web console** (`/ui`): tabler.io and htmx, rendered by the backend, in English and German.
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
analytics/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by ANALYTICS_* variables and VCAP_SERVICES)
│   ├── views/               Diet templates of the web console
│   ├── source/uim/platform/analytics/
│   │   ├── domain/          entities (DataConnection, InsightAsset, tenants, users, roles, log),
│   │   │                    enumerations, lifecycle and connection checks, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, storages)
│   │   ├── application/     use cases, application services (housekeeping, statistics,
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

- **Connections** to SAP Datasphere, SAP HANA, S/4HANA, BW/4HANA, OData services, SQL databases or file uploads.
  - Each connection has a mode (live or import), an authentication (SSO, basic, OAuth 2.0 or none), a source system, an address (http(s), hdb or JDBC), a technical user and a default schema.
  - The type is fixed after creation.
  - **Check** tests a connection. Housekeeping rechecks every connection that is due (`connectionCheckSeconds`).
  - A connection that assets still use cannot be deleted.
- **Assets**: stories, dashboards, models, planning views and datasets.
  - Each asset has a folder, a connection, dimensions, measures and tags, and a visibility (private, team or public).
  - Names are unique within a folder.
  - Lifecycle: **draft → published**, then **unpublish** (back to draft), **archive** (read-only) and **restore** (back to draft).
  - Publishing needs a usable connection, and models and planning views also need measures. Every publication raises the version.
  - **Copy** creates a new draft with the same definition.
  - A published asset can be deleted only by an administrator.
- **Overview**: key figures (each opens its filtered list), the quotas of the plan, failing connections and recently changed assets. From here you can create a new asset, load demo content or run housekeeping.
- **Header**:
  - Central search over connections and assets (name, description, folder, source system, tags). Administrators also find users, roles and tenants.
  - Notifications report failing connections, published assets without a usable connection, stale drafts (`staleDraftDays`), quotas near their limit, locked users, failed logins and changes.
  - The help dialog opens on the topic of the current page.
- **User menu**: profile, settings (theme, density, start page, notification polling), language (English/Deutsch), password change and sign-out.
- **Identity and access**: built-in login (HS256 JWT, PBKDF2 passwords, lockout after failed attempts) or XSUAA (RS256) behind the approuter. It includes user and role management and an audit log.

  | Scope | Allows | Built-in role |
  |---|---|---|
  | Read | see connections, published and team content, the key figures | Viewer |
  | Publish | publish and unpublish assets (includes Read) | Publisher |
  | Manage | create, change and delete connections and assets; check, archive, restore, copy; files, demo content, housekeeping (includes Publish) | Modeler |
  | Admin | users, roles, audit log and tenants | Administrator |

- **Multi tenancy**: every tenant has its own connections, assets, files, users and roles.
  - The provider tenant onboards tenants, each with the built-in roles and a first administrator.
  - Suspending a tenant blocks all logins and access. Offboarding removes all of its data.
  - Tenants can override the limits of their plan:

  | Plan | Connections | Assets | Users |
  |---|---|---|---|
  | free | 2 | 50 | 5 |
  | standard | 20 | 5,000 | 100 |
  | enterprise | unlimited | unlimited | unlimited |

## Web console (`/ui`)

A server-rendered console that runs next to the Fiori app and needs no Node build. Without a Fiori app, `/` opens it.

- **Pages**: dashboard, connections (with check), assets (filtered by kind and status; publish, unpublish, archive, restore) and file storage. Administrators also get users, roles, the rights matrix and the audit log.
- **Sidebars**: the left one holds the navigation. The right one shows the user, their rights, the notifications and help. Both remember their state (`Alt+[`, `Alt+]`).
- **Security**: the token is kept in an HttpOnly, SameSite=Strict cookie, and every POST needs a CSRF token. Behind the approuter the `Authorization` header is used instead.
- **Fiori app or API only**: creating and changing connections, assets and tenants.

## File storage

Files per tenant (exports, images, documentation), optionally in a folder and linked to an asset.

- Read may list and download files. Manage may upload files and delete their own. Admin may delete any file.
- Uploads, downloads and deletions go to the audit log.
- With `storage=memory`, files are kept in memory. With any other storage, they are on disk under `fileStorageDir/<tenant>/`.

## Limits to know about

- Connection checks validate the definition (address, authentication, technical user). They do not open a network connection to the source system.
- Assets hold the definition and lifecycle of the content (dimensions, measures, folder, visibility), not the rendered charts or data.
- Several instances need MongoDB as shared storage. SQLite and the JSON file allow only one writer.

## Build and run

uim-framework `~main` currently builds with **dmd** only (ldc2 fails).

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

ANALYTICS_JWT_SECRET=$(openssl rand -base64 48) ANALYTICS_ADMIN_PASSWORD='change me now' \
  ./build/uim-analytics-platform-service
# Fiori app: http://localhost:8112/app/index.html  (user admin)
# Console:   http://localhost:8112/ui
```

Without `ANALYTICS_ADMIN_PASSWORD`, the first start generates a password and writes it to the log. With `ANALYTICS_AUTH_MODE=open`, the service runs without a login (development only).

```bash
./build/uim-analytics-cli seed --storage=sqlite              # demo content in an empty tenant
./build/uim-analytics-cli connections --status=error --storage=sqlite
./build/uim-analytics-cli check warehouse --storage=sqlite   # exit code 1 if it fails
./build/uim-analytics-cli publish budget-2027 --storage=sqlite
./build/uim-analytics-cli help
```

### Tests

| What | How |
|---|---|
| Backend | `dub test --compiler=dmd`; set `ANALYTICS_TEST_MONGO_URI` to include MongoDB |
| Frontend units | open `/app/test/unit/unitTests.qunit.html` |
| Frontend journey (OPA5) | open `/app/test/integration/opaTests.qunit.html` with the server in open mode and the demo content; it publishes `budget-2027` |

## API

REST under `/api/v1/analytics`. Every call goes through the OData engine, so validation and authorization are the same in all channels.

| Method | Path | |
|---|---|---|
| GET, POST, PUT, PATCH, DELETE | `/connections`, `/assets`, `/tenants`, `/users`, `/roles` | `$filter`, `$orderby`, `$top`, `$skip`, `$search` |
| GET | `/logs` | audit log |
| POST | `/connections/{id}/check` | `{connectionId, ok, status, message}` |
| POST | `/assets/{id}/publish`, `…/unpublish`, `…/archive`, `…/restore`, `…/copy` (`{name}`) | |
| GET | `/connections/{id}/assets` | |
| POST | `/housekeeping`, `/demo-data`, `/users/{id}/unlock`, `/logs/purge` | |
| GET, POST | `/files` | list (`?folder=`); upload: the body is the file, `?fileName=&folder=&assetId=&description=` |
| GET, DELETE | `/files/{id}`, GET `/files/{id}/content` | metadata, delete, download |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta` | |

OData v4 lives under `/odata/v4/analytics`.

- **Entity sets**: Connections, Assets, Tenants, Users, Roles, LogEntries, plus the singleton Statistics.
- **Actions**: CheckConnection, PublishAsset, UnpublishAsset, ArchiveAsset, RestoreAsset, CopyAsset, RunHousekeeping, SeedDemoData, UnlockUser, PurgeLogs.

Other endpoints:

- **Authentication**: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`.
- **Health**: `/health`.
- The language comes from `Accept-Language`, the tenant from the token.

## Configuration

Later sources win:

1. `backend/config/default.json`
2. environment variables: `ANALYTICS_` plus the key in upper snake case, e.g. `ANALYTICS_DEFAULT_LANGUAGE`
3. `VCAP_SERVICES`: the user-provided service `analytics-config`, XSUAA and MongoDB

| Key | Default | |
|---|---|---|
| port | 8112 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | open, jwt (built-in login), xsuaa |
| jwtSecret, adminUser, adminPassword | | token secret (≥ 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| connectionCheckSeconds | 3600 | how often housekeeping rechecks a connection (60 s … 30 days) |
| staleDraftDays | 30 | drafts older than this are reported in the notifications |
| logRetentionDays | 30 | housekeeping of the audit log |
| housekeepingIntervalSeconds | 60 | 0 turns the worker off |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| webConsole | true | the console under `/ui` |
| fileStorageDir, maxFileBytes | data/files, 16777216 | root of the file storage, largest file |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-analytics_2.0.0.mtar`.
  - The zone id (`zid`) in each token is the tenant, so set `defaultTenant` in the service `analytics-config` to the zone id of the provider subaccount.
  - The role collections are AnalyticsViewer, AnalyticsPublisher, AnalyticsModeler and AnalyticsAdministrator.
  - For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` there.
- **Containers**: `docker build -t uim-platform/analytics .` from this folder (Podman: `podman build -f Containerfile …`). The image uses SQLite on the volume `/data`.
- **Kubernetes**:
  1. Copy `k8s/secret.example.yaml` to `k8s/secret.yaml` and fill it in.
  2. Apply `configmap.yaml`, `secret.yaml`, `pvc.yaml`, `deployment.yaml` and `service.yaml` from `k8s/`.

  Do not apply the whole directory: that would also apply the example secret.

Architecture: [naf.md](naf.md) (NAF v4 views) and [uml.md](uml.md) (component, class and sequence diagrams).

## License

Apache 2.0, see [LICENSE](../LICENSE).
