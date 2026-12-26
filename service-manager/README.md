# Service Manager — UIM Platform

A service manager modelled on **SAP BTP Service Manager**. It is the central registry of runtime
**platforms** and **Open Service Broker (OSB)** compatible **service brokers**, and it keeps their
**catalog** of offerings and plans in sync. It provisions **service instances** and **bindings**,
tracks every broker call as an **operation**, and attaches **labels** to any resource. It is
multi-tenant and has its own login with users and roles; on SAP BTP it uses XSUAA instead.

The backend is written in D with vibe.d 0.10.7 and follows hexagonal (Clean) Architecture. One
EDM model drives five front ends that behave the same way:

| Front end | Entry point | Purpose |
|---|---|---|
| **Web console** | `/ui` | server-rendered pages (Diet, tabler.io, htmx) with two collapsible sidebars; needs no approuter and no CDN |
| **OData v4** | `/odata/v4/service-manager` | SAP Fiori 3 UI (`$metadata` with UI annotations, `$batch`, `$filter`, `$search`, `$count`, actions) |
| **REST / JSON** | `/api/v1/service-manager` | scripts, other services, the legacy paths of v1 |
| **CLI** | `uim-service-manager-cli` | administration, automation, demo data |
| **GtkD GUI** | `uim-service-manager-gui` | desktop entity browser (GTK 3) |

All five call the same driving ports through the same `ODataEngine`. Validation, scopes, query
options and error codes are therefore identical everywhere.

## What it does

- **Platforms**: register Cloud Foundry, Kubernetes, Kyma, Neo or other environments. Credentials are write-only.
- **Service brokers**: register OSB brokers and **sync the catalog** (`GET /v2/catalog`, `X-Broker-API-Version: 2.17`). The sync creates and updates offerings and plans by catalog id, and it marks offerings the broker no longer advertises as `removed`. It can also run periodically in the background.
- **Catalog**: offerings (category, bindable, plan-updateable, tags) and plans (pricing, quota `maxInstances`, schemas).
- **Instances**: provisioning, plan and parameter updates, and deprovisioning, governed by a lifecycle state machine and provisioning rules.
- **Bindings**: created only for ready, usable and bindable instances. Credentials are generated when the caller supplies none.
- **Operations**: every create, update, delete, bind and unbind call is recorded. In **asynchronous** mode, operations stay `inProgress` until a broker callback finishes them (`CompleteOperation`).
- **Labels**: key/value pairs on any resource. A key is unique per resource, and labels are deleted together with their resource.
- **Statistics**: a singleton with tenant KPIs (ready, pending and failed instances; running and failed operations; and more).
- **Multi-tenancy**: each tenant has its own platforms, brokers, catalog, instances, bindings, users, roles and audit log. The provider tenant onboards, suspends and offboards tenants, and each plan limits what a tenant may create.
- **File storage**: configurations, certificates and manuals per tenant, in folders and optionally linked to a service instance, with a size limit and a quota. See [File storage](#file-storage).
- **Access**: sign-in, password change, profile, users, roles and their rights, with a lockout after failed logins. See [Security](#security).
- **Notifications and search**: failed brokers, instances and operations and nearly used-up quotas as notifications; one search over all resources.
- **Audit log**: sign-ins and changes, with user, time and severity. It never contains credentials.
- **Monitoring**: requests, errors and response times per interface and the recent log, for administrators of the provider tenant.
- **Six languages**: English, German, French, Spanish, Japanese and Turkish for both user interfaces and all error messages (`Accept-Language`).

### Business rules

| Rule | Error |
|---|---|
| Names are unique: platforms, brokers and instances per tenant; offerings per broker; plans per offering; bindings per instance | 409 Conflict |
| New instances need an `active` broker, an `available` offering, free plan quota and an `active` platform (if one is given) | 422 BusinessRuleViolation |
| A plan change must stay within the same offering, and the offering must be `planUpdateable` | 422 |
| Bindings need an instance in state `created`, a usable instance, and a bindable offering and plan | 422 |
| The plan of the tenant limits instances, bindings and users | 422 |
| A tenant always keeps one active administrator; a role that users still have cannot be deleted | 422 |
| Delete is refused while the resource is still used: a platform hosting instances, a broker with instances, an offering with plans, a plan with instances, an instance with bindings, an operation that is still running | 422 |
| Lifecycle transitions are enforced (see [uml.md](uml.md#state-machines)) | 422 |
| Unknown properties, wrong EDM types, invalid enum values, invalid JSON text | 400 BadRequest |
| Broker unreachable, or broker returned an invalid catalog | 502 BadGateway |

## Layout

```
service-manager/
├── mta.yaml                    MTA: backend + approuter + XSUAA for SAP BTP (mbt build → cf deploy)
├── backend/                    D / vibe.d service
│   ├── dub.sdl                 configs: defaultRun (server), cli, gui, defaultTest
│   ├── config/default.json     default configuration
│   ├── tests/                  integration tests (dub test --config=defaultTest), console_test.py (end to end)
│   ├── resources/messages/     messages of the service, one file per language (compiled in)
│   ├── views/                  web console: Diet templates, i18n/ (texts), assets/ (tabler, htmx, icons; compiled in)
│   ├── Dockerfile, Containerfile
│   └── source/
│       ├── app.d  cli.d  gui.d             entry points (composition roots)
│       └── uim/platform/service_manager/
│           ├── domain/          entities, enumerations, types (ids, catalog), services
│           │                    (validation, lifecycle, provisioning policy, catalog reconciler), exceptions
│           ├── ports/           usecases (driving), services, repositories, gateways,
│           │                    storages (driven), driving.d
│           ├── application/     usecases (interactors), services (operation tracker, statistics,
│           │                    resource directory, demo data), dtos
│           ├── persistence/     repositories (DocumentRepository), mappers, records, storages
│           ├── infrastructure/  configuration, security, monitoring, clients (OSB), workers (catalog sync,
│           │                    log retention), i18n, logging, container (composition root)
│           └── presentation/    odata (EDM model, engine wiring, serializers), http (REST, files, monitoring,
│                                auth, health), cli, gtk (GtkD), web (console, static Fiori app)
├── frontend/                   SAP Fiori 3 / UI5 app (view, controller, fragment, model, i18n, localService, test)
├── approuter/                  @sap/approuter: xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
├── k8s/                        ConfigMap, Deployment (+PVC), Service, secret.example.yaml
├── README.md  uml.md  naf.md
```

## Build and run

Prerequisites: a D compiler (DMD 2.11x or LDC 1.36+), DUB and the OpenSSL headers. DUB fetches `uim-framework` and
`uim-foundation` from GitHub. The examples use DMD for fast builds; the containers and the MTA use LDC.

```bash
cd service-manager/backend

dub build --compiler=dmd                      # server   → build/uim-service-manager-platform-service
dub build --compiler=dmd --config=cli         # CLI      → build/uim-service-manager-cli
dub build --compiler=dmd --config=gui         # GtkD GUI → build/uim-service-manager-gui (needs GTK 3 runtime)
dub test  --compiler=dmd --config=defaultTest # unit + integration tests
```

### Local development

```bash
cd service-manager/backend
./build/uim-service-manager-cli passwd admin         # asks for the administrator's password
./build/uim-service-manager-cli seed                 # demo platforms, broker, catalog, instance, binding
./build/uim-service-manager-platform-service         # http://localhost:8113
```

Without the `passwd` step, the first start creates the user `admin` with the password from
`SERVICE_MANAGER_ADMIN_PASSWORD`. If that is empty, it generates one and writes it to the log once.
Set `SERVICE_MANAGER_JWT_SECRET` (at least 32 characters) so that sessions survive a restart.
`SERVICE_MANAGER_AUTH_MODE=open` switches the login off for local experiments.

- Web console: <http://localhost:8113/ui>; `/` redirects to it.
- Fiori app: <http://localhost:8113/app/index.html>, served from `../frontend` when `frontendDir` is set.
- OData: <http://localhost:8113/odata/v4/service-manager/$metadata>
- REST: <http://localhost:8113/api/v1/service-manager/service-instances>
- GUI: `./build/uim-service-manager-gui --refresh=5`

With `storage: "file"` (the default in `config/default.json`), the server, the CLI and the GUI
share the snapshot file `data/service-manager.json`. Changes made in one appear in the others.

Running through the approuter locally: fill in `approuter/default-env.json`, then run
`cd approuter && npm install && npm start`, and open <http://localhost:5000>.

### CLI

```bash
CLI=./build/uim-service-manager-cli
$CLI help
$CLI sets                                              # entity sets, singleton, actions
$CLI list ServiceInstances --filter="status eq 'created'" --orderby=name --select=name,status
$CLI create ServiceBrokers --name=my-broker --brokerUrl=https://broker.example.com --credentials=user:pw
$CLI sync-catalog <brokerId>            # or: sync-catalog --all
$CLI create ServiceInstances --name=orders-db --planId=<planId> --parameters='{"size":"S"}'
$CLI create ServiceBindings --name=orders-key --instanceId=<instanceId>
$CLI complete-operation <operationId> [--failed --error="broker timeout"]   # asynchronous mode
$CLI delete ServiceInstances <id> --yes
$CLI stats --json
$CLI upload ./ca.pem --folder=certs --instance=<instanceId>   # file storage
$CLI download <fileId> ./ca-copy.pem
echo "$NEW_PASSWORD" | $CLI passwd <user>  # reads the password from standard input
$CLI unlock <user>
$CLI config                              # effective configuration, secrets masked
```

Global options: `--tenant`, `--user`, `--json`, `--csv`, `--storage=memory|file`,
`--data-file=<path>`, `--config-dir=<dir>`, `--lang=en|de|fr|es|ja|tr`, `--async`. The CLI and the GUI work directly
on the data file and need no login, so protect that file.
Exit codes: `0` ok, `1` business or protocol error, `2` usage error.

## HTTP interfaces

### OData v4: `/odata/v4/service-manager`

| Entity set | Key | Read scope | Write scope | Operations |
|---|---|---|---|---|
| `Platforms` | `id` | Read | Admin | CRUD |
| `ServiceBrokers` | `id` | Read | Admin | CRUD |
| `ServiceOfferings` | `id` | Read | Admin | CRUD |
| `ServicePlans` | `id` | Read | Admin | CRUD |
| `ServiceInstances` | `id` | Read | Write | CRUD (`DELETE` = deprovision) |
| `ServiceBindings` | `id` | Read | Write | create, read, delete (bindings are immutable) |
| `Operations` | `id` | Read | Admin | read, delete (final operations only) |
| `Labels` | `id` | Read | Write | CRUD |
| `Files` | `id` | Read | Write | read, change name, folder, description and instance, delete; contents are uploaded with REST |
| `Users` | `id` | Admin | Admin | CRUD (`password` is write-only) |
| `Roles` | `id` | Admin | Admin | CRUD (built-in roles cannot be deleted; the scopes of `Administrator` are fixed) |
| `Tenants` | `id` | Admin | Admin | CRUD, provider tenant only (`DELETE` = offboard with all data) |
| `LogEntries` | `id` | Admin | — | read |
| `Statistics` (singleton) | `tenantId` | Read | — | read |

Actions, which require the `Admin` scope:

- `POST SyncBrokerCatalog` with `{"brokerId": "…"}` returns a `CatalogSyncResult`.
- `POST CompleteOperation` with `{"operationId": "…", "succeeded": true, "errorMessage": "…"}` returns an `OperationResult`.
- `POST SeedDemoData` with `{}` fills an empty tenant with demo content.
- `POST UnlockUser` with `{"id": "…"}` returns the user.
- `POST PurgeLogs` with `{}` removes audit entries older than `logRetentionDays`.

Supported: `$filter`, `$orderby`, `$select`, `$search`, `$top`, `$skip`, `$count`, `/$count`,
`$batch` (multipart and JSON), `Prefer: return=minimal`, `X-CSRF-Token: Fetch`. Server-driven paging
is limited by `maxPageSize`.

### REST: `/api/v1/service-manager`

| Method | Path | Result |
|---|---|---|
| GET | `/{resource}?filter=&orderby=&select=&search=&top=&skip=` | `{"items": [...], "totalCount": n}` |
| POST | `/{resource}` | 201 entity |
| GET | `/{resource}/{id}` | entity |
| PUT / PATCH | `/{resource}/{id}` | merged entity |
| DELETE | `/{resource}/{id}` | 204 |
| GET | `/statistics` | statistics |
| POST | `/service-brokers/{id}/sync` | catalog sync result |
| POST | `/operations/{id}/complete` | operation result (body: `succeeded`, `errorMessage`) |
| GET | `/notifications` | notifications of the tenant |
| GET | `/search?q=&top=` | hits over all resources the caller may read |
| POST | `/files` | 201 file; `multipart/form-data` with `file`, `folder`, `description`, `instanceId` |
| GET | `/files/{id}/content` | the content, always as attachment |
| GET | `/monitoring` | requests per interface and the recent log (Admin, provider tenant) |
| POST | `/users/{id}/unlock`, `/logs/purge` | as the actions above |
| GET | `/health`, `/api/v1/service-manager/health` | `{"status": "UP", ...}` |

`{resource}` is one of `platforms`, `service-brokers`, `service-offerings`, `service-plans`,
`service-instances`, `service-bindings`, `operations`, `labels`, `files`, `users`, `roles`, `tenants`, `logs`. Errors have the form
`{"error": {"code": "...", "message": "..."}}` and carry the HTTP status from the rules table above.

### Login: `/auth`

| Method | Path | Purpose |
|---|---|---|
| GET | `/auth/config` | mode, languages, whether a login is needed (public) |
| POST | `/auth/login` | `{username, password, tenant?}` returns `{access_token, expires_in, scope, user}` |
| GET / PATCH | `/auth/me` | the caller / change the own name, e-mail and language |
| POST | `/auth/password` | `{currentPassword, newPassword}` |
| POST | `/auth/logout` | 204; the client discards its token |

Send the token as `Authorization: Bearer <access_token>`.

## Security

| Mode | When | Tenant and user |
|---|---|---|
| `jwt` | `config/default.json` | built-in login, HS256 token |
| `xsuaa` | as soon as an XSUAA service is bound; overrides `authMode` | XSUAA token (RS256), tenant from `zid` |
| `open` | `SERVICE_MANAGER_AUTH_MODE=open` | headers `X-Tenant-Id` and `X-User-Id`, all scopes; local use only |

The scopes are `Read`, `Write` and `Admin`. `Write` and `Admin` each include `Read`, but `Admin` does
not include `Write`. The built-in roles are `Viewer` (Read), `Developer` (Read, Write) and
`Administrator` (all three). Administrators can create further roles and change
the rights of all roles but `Administrator`.

- Passwords are stored as salted PBKDF2 hashes. After 5 failed logins an account is locked for 15 minutes; running sessions continue.
- Changed roles, locks and deletions take effect at once, also for tokens that were issued before (built-in login).
- Signing out discards the token in the browser. The token itself stays valid until it expires (`tokenTtlSeconds`).
- The console keeps the token in an `HttpOnly`, `SameSite=Strict` cookie. Every change needs a CSRF token, and a content security policy allows only its own scripts.
- HTTPS: set `tlsCertFile` and `tlsKeyFile`, or let a proxy or the approuter terminate TLS.
- Tokens signed elsewhere with the same HS256 secret are refused if the user does not exist here.
- Binding credentials are readable with `Read`, as in 2.0. Platform and broker credentials are write-only.

### Tenants

The tenant named by `defaultTenant` is the provider. Its administrators manage the others under
Administration → Tenants, or with the `Tenants` entity set.

| Plan | Instances | Bindings | Users |
|---|---|---|---|
| `free` | 3 | 10 | 5 |
| `standard` | 100 | 1000 | 100 |
| `enterprise` | unlimited | unlimited | unlimited |

`maxInstances`, `maxBindings` and `maxUsers` override the plan for one tenant. The provider tenant is
unlimited. A suspended tenant keeps its data, but nobody can use it.

With XSUAA, the tenant is the `zid` of the token, and a tenant that is not in the registry is let in.
`xs-security.json` uses `tenant-mode: dedicated`; subscriptions from other subaccounts would also need
`shared` and a SaaS registry service, which this project does not include.

## File storage

Files belong to a tenant. Their descriptions are in the data file, their contents in `filesDir`.

- `Read` allows listing and downloading, `Write` allows uploading, moving and deleting.
- The content of a file never changes; upload a new file instead. A SHA-256 checksum is stored with it.
- `maxFileMb` limits one file, `fileQuotaMb` all files of a tenant.
- Offboarding a tenant deletes its files.

## User interface

### Web console (`/ui`)

- **Left sidebar**: navigation. It collapses to icons with the button at its foot or <kbd>Alt</kbd>+<kbd>[</kbd>.
- **Right sidebar**: tenant, roles and rights of the user, notifications with an unread counter, and help for the page. It is hidden and shown with the button in the header or <kbd>Alt</kbd>+<kbd>]</kbd>.
- The browser remembers the state of both sidebars. On small screens they open over the page.
- **Rights**: a matrix of roles and rights, where a click grants or revokes a right; below it the effective rights of every user and the rights each area needs. A role can be copied as a starting point.
- **File storage**: upload, folders, usage, download.
- **Language**: menu in the header. The choice is stored in the profile.

With XSUAA, users and roles are maintained in SAP BTP, so the console hides these pages.

### Fiori app (`/app/index.html`)

The Fiori app has pages for the overview, instances (with a detail page), bindings, catalog, brokers,
platforms, operations, labels and administration (users, roles, tenants, audit log). The header has:

- **Search** over all resources; a hit opens its page.
- **Notifications** with the number of unread entries.
- **Help** for the current page.
- **User menu**: profile, settings (theme, density, start page, refresh interval), language, password change and sign-out.

The file storage, the rights matrix and the monitoring exist only in the web console.

Both interfaces hide buttons the user has no permission for; the server checks the scopes in any case.

## Configuration

Precedence, lowest first: built-in defaults → `config/default.json` → `config/<UIM_PROFILE>.json`
→ `SERVICE_MANAGER_*` environment variables → Cloud Foundry `PORT` / `VCAP_SERVICES` → command line
options (CLI and GUI).

| Key | Environment variable | Default | Meaning |
|---|---|---|---|
| `host` / `port` | `SERVICE_MANAGER_HOST` / `_PORT` | `0.0.0.0` / `8113` | listen address |
| `storage` | `SERVICE_MANAGER_STORAGE` | `memory` (`file` in default.json) | `memory` or `file` |
| `dataFile` | `SERVICE_MANAGER_DATA_FILE` | `data/service-manager.json` | JSON snapshot of the file store |
| `defaultTenant` | `SERVICE_MANAGER_DEFAULT_TENANT` | `default` | tenant if neither token nor header names one |
| `restPath` / `odataPath` | `…_REST_PATH` / `…_ODATA_PATH` | `/api/v1/service-manager` / `/odata/v4/service-manager` | service roots |
| `maxPageSize` | `…_MAX_PAGE_SIZE` | `200` | server-driven paging |
| `syncProvisioning` | `…_SYNC_PROVISIONING` | `true` | `false` = asynchronous operations |
| `brokerApiVersion` / `brokerTimeoutSeconds` | `…_BROKER_API_VERSION` / `…_BROKER_TIMEOUT_SECONDS` | `2.17` / `10` | OSB client |
| `catalogSyncMinutes` / `catalogSyncTenants` | `…_CATALOG_SYNC_MINUTES` / `…_CATALOG_SYNC_TENANTS` | `0` / `["default"]` | background catalog sync (`0` = off) |
| `authMode` | `…_AUTH_MODE` | `open` (`jwt` in default.json) | `open` or `jwt`; an XSUAA binding wins |
| `requireAuthentication` | `…_REQUIRE_AUTHENTICATION` | `false` | 2.0 setting; `true` means `authMode: jwt` |
| `jwtSecret` / `tokenTtlSeconds` | `…_JWT_SECRET` / `…_TOKEN_TTL_SECONDS` | `""` / `3600` | signs the tokens, at least 32 characters; empty = random at each start |
| `adminUser` / `adminPassword` | `…_ADMIN_USER` / `…_ADMIN_PASSWORD` | `admin` / `""` | administrator created on the first start; empty = generated and logged once |
| `minPasswordLength` / `passwordIterations` | `…_MIN_PASSWORD_LENGTH` / `…_PASSWORD_ITERATIONS` | `10` / `120000` | password rule, PBKDF2 rounds |
| `maxFailedLogins` / `lockSeconds` | `…_MAX_FAILED_LOGINS` / `…_LOCK_SECONDS` | `5` / `900` | lockout |
| `defaultLanguage` | `…_DEFAULT_LANGUAGE` | `en` | `en`, `de`, `fr`, `es`, `ja` or `tr`, for requests without `Accept-Language` |
| `logRetentionDays` | `…_LOG_RETENTION_DAYS` | `30` | age at which audit entries are removed |
| `maxRequestBytes` | `…_MAX_REQUEST_BYTES` | `4194304` | largest request body except for uploads |
| `consolePath` | `…_CONSOLE_PATH` | `/ui` | web console (`off` = none; `/` then leads to the Fiori app) |
| `filesDir` | `…_FILES_DIR` | `files` next to `dataFile` | contents of the file storage |
| `maxFileMb` / `fileQuotaMb` | `…_MAX_FILE_MB` / `…_FILE_QUOTA_MB` | `20` / `500` | largest file, quota per tenant (`0` = unlimited) |
| `tlsCertFile` / `tlsKeyFile` | `…_TLS_CERT_FILE` / `…_TLS_KEY_FILE` | `""` | PEM files; both set = HTTPS |
| `frontendDir` | `…_FRONTEND_DIR` | `../frontend` | serve the Fiori app at `/app` (`""` = off) |

**Security**: when an XSUAA service is bound (`VCAP_SERVICES`), tokens are verified with RS256 and
the scopes `Read`, `Write` and `Admin` are enforced. Without XSUAA, `requireAuthentication` together
with `jwtSecret` enables HS256. Otherwise the service is open for local development, and the
tenant and user come from the `X-Tenant-Id` and `X-User-Id` headers.

## Deployment

**SAP BTP / Cloud Foundry**

```bash
mbt build && cf deploy mta_archives/uim-service-manager_3.1.0.mtar
```

Assign the role collections `ServiceManagerViewer`, `ServiceManagerDeveloper` or `ServiceManagerAdministrator`.

**Docker / Podman** (build context: the `service-manager` directory)

```bash
docker build -f backend/Dockerfile -t uim-platform/service-manager .
docker run -p 8113:8113 -e SERVICE_MANAGER_JWT_SECRET=... -e SERVICE_MANAGER_ADMIN_PASSWORD=... -v sm-data:/data uim-platform/service-manager
```

**Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml` (git-ignored) and fill it in. Then apply
`secret.yaml`, `configmap.yaml`, `deployment.yaml` and `service.yaml`; do not apply the whole directory, because
the example secret has the same name. This creates the Secret, a ConfigMap, a Deployment with a PVC on `/data`, and a ClusterIP Service on port 8113.

> The JSON file store is single-writer and keeps the whole data set in one file. Use it for
> development, demos and single-node setups. For production, add a database-backed
> `IDocumentStore` (a driven port of `uim-framework:service`). Nothing above the persistence
> layer changes.

## Testing

- `dub test --config=defaultTest` runs the domain unit tests, the mapper and repository tests, the
  config tests, the OSB parser tests, the CLI end-to-end test, and `tests/lifecycle.d`. The
  lifecycle suite covers asynchronous provisioning, quotas, retired offerings, label cascades,
  write-only secrets and tenant isolation. `tests/access.d` covers login, lockout, users, roles, tenants,
  quotas, files, changed rights, search, notifications, the audit log and the German messages.
- `python3 tests/console_test.py` starts the built server with temporary data and checks the web console in all six
  languages, the file storage, rights, tenants, request limits and HTTPS. It needs Python 3 and `openssl`.
- Frontend: `frontend/test/unit/unitTests.qunit.html` (unit tests) and
  `frontend/test/integration/opaTests.qunit.html` (OPA5 journey), or both with `frontend/test/testsuite.qunit.html`.
  Open them through the server, e.g. <http://localhost:8113/app/test/testsuite.qunit.html>. The journey needs
  `SERVICE_MANAGER_AUTH_MODE=open` and the demo content.

## Changes in 3.1

Check these before upgrading from 3.0:

- `/` now leads to the web console instead of the Fiori app, which stays at `/app/index.html`.
- Changed roles apply at once, no longer at the next login.
- Uploads need space in `filesDir`. On Cloud Foundry this directory is as short-lived as the data file.
- The module `presentation.gui` is now `presentation.gtk`.
- Log entries of severity `warning` are now written with the level `warn`; they appeared as `info`.

New:

- Web console with two collapsible sidebars, rights matrix, file storage and monitoring.
- French, Spanish, Japanese and Turkish in both user interfaces, the messages and the CLI.
- File storage with REST, OData and the CLI commands `upload` and `download`.
- HTTPS without a proxy.

## Changes in 3.0

Check these before upgrading from 2.0:

- **A login is now required by default.** Clients without a token get `401`. Pass a token, or set `authMode` to `open` for local use.
- `jwtSecret` needs at least 32 characters.
- HS256 tokens are accepted only for users that exist in the service.
- The container images are built from the `service-manager` directory, no longer from the repository root.
- Kubernetes needs the secret `service-manager-secrets` with `jwtSecret` and `adminPassword`.

New:

- Login, password change, profile, user and role management, audit log.
- Tenant registry with plans, quotas, suspension and offboarding.
- Notifications, central search and help. The user interface is rewritten as a Fiori shell in English and German.
- CLI commands `passwd` and `unlock`, option `--lang`; action `SeedDemoData`.

## Changes in 2.0

- Moved to the `backend/`, `frontend/`, `approuter/` layout with `mta.yaml`.
- Added an OData v4 endpoint, a CLI, a GtkD GUI and a SAP Fiori 3 app. All of them, and REST, go through one engine.
- Added real business rules: a lifecycle state machine, provisioning policy, quotas, referential integrity and unique names.
- Added OSB catalog sync with reconciliation and an optional background worker.
- Added asynchronous operations with `CompleteOperation`. Synchronous mode remains the default.
- Added a persistent, shared file store, replacing the in-memory-only store.
- Added typed configuration with the environment, profile and VCAP layers, and XSUAA/HS256 security.
- Secrets of platforms and brokers are now write-only.
- REST: deletes answer `204`, lists answer `{items, totalCount}`, and errors use a uniform `{error: {code, message}}` body.
  The `POST /operations` endpoint was removed, because operations are created by the service.

## License

Apache-2.0
