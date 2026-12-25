# Solution Lifecycle Service

Manages multitarget applications (MTA) of a tenant from the archive to the running solution: deploy, update, undeploy, and subscribe to solutions of other tenants. Part of the UIM platform, modelled on SAP Solution Lifecycle Management.

An **archive** holds one version of an MTA; its deployment descriptor supplies id, version, modules and dependencies. Deploying it into a space creates a **solution**. Every deployment, update, undeployment and subscription runs as an **operation** with progress and log. **Provided** solutions are offered to the other tenants, which use them through **subscriptions**.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a web console, a file storage, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Web console** (`/ui`): tabler.io and htmx, rendered by the backend from Diet templates (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all modules together.

> **The deployer is simulated.** Operations go through their steps, but no platform is called. A real deployer implements `IDeploymentGateway` (`ports/gateways/deployments.d`) and is wired in the container. The `.mtar` file itself can be kept in the file storage.

```
solution-lifecycle/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by SOLUTION_LIFECYCLE_* variables and VCAP_SERVICES)
│   ├── docs/                lifecycle, descriptors and the deployment gateway
│   ├── source/uim/platform/solution_lifecycle/
│   │   ├── domain/          entities, enumerations, versions, descriptors, upgrades, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, gateways, clock)
│   │   ├── application/     use cases, application services (statistics, notifications, search, demo data), DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), i18n, logging, monitoring, clients, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, web console, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   ├── views/               Diet templates of the web console (compiled into the binary)
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
└── k8s/                     Kubernetes manifests (secret.example.yaml is a template)
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/solution-lifecycle.md](backend/docs/solution-lifecycle.md) for the lifecycle rules.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

SOLUTION_LIFECYCLE_JWT_SECRET=$(openssl rand -base64 48) SOLUTION_LIFECYCLE_ADMIN_PASSWORD='change me now' \
  ./build/uim-solution-lifecycle-platform-service
# Fiori:   http://localhost:8097/app/index.html  (user admin)
# Console: http://localhost:8097/ui
```

"Create demo content" on the overview adds five archives, four solutions (one with an update, one provided, one failed) and their operations. With `SOLUTION_LIFECYCLE_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-solution-lifecycle-cli seed
./build/uim-solution-lifecycle-cli register mtad.json --file-name=shop.mtar
./build/uim-solution-lifecycle-cli deploy shop-1.2.0 --space=qa --wait
./build/uim-solution-lifecycle-cli solutions --status=deployed
./build/uim-solution-lifecycle-cli upgrade <solution id> shop-1.2.0 --wait
./build/uim-solution-lifecycle-cli operation-log <operation id>
```

## Features

- **Archives**: registered with a deployment descriptor (mtad as JSON), or with id and version alone. The descriptor is checked: names are unique and every required name is provided. The content is fixed afterwards; an archive in use cannot be deleted.
- **Solutions**: one MTA id per space. Deploy, update to another archive of the same id (with an optional extension descriptor), undeploy. A failed update keeps the previous version and marks the solution as failed. Newer archives are shown as available updates.
- **Operations**: one at a time per solution, advanced by a worker (`operationIntervalSeconds`) or by polling. They can be aborted; the solution then returns to its previous state.
- **Subscriptions**: solutions of type *provided* are offered to all other active tenants. A solution with subscribers cannot be undeployed.
- **Overview**: key figures that lead to the filtered lists, quotas of the plan, running and failed operations, available updates.
- **Header**: central search (solutions, archives, operations, subscriptions; users, roles and tenants for administrators), notifications (failed, running and finished operations, updates, quotas, locked users, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.
- **Administration**: users (create, lock, unlock, roles), roles (scopes), tenants and the audit log.

## Web console (`/ui`)

- **Left sidebar**: navigation, limited to what the user may do; it collapses to icons.
- **Right sidebar**: the user with roles and rights, help for the page and notifications (refreshed every 60 s); it can be closed. Below 1200 px it covers the page and starts closed.
- The browser remembers both states. Shortcuts: `Alt+[` and `Alt+]`.
- **Pages**: dashboard, solutions, archives (register, deploy), operations (live progress, abort), subscriptions, file storage. Administrators also get users, roles, the rights matrix and the audit log. Tenants are managed in the Fiori app or over the API.
- **Rights**: a click in the matrix grants or revokes a right of a role. In the console, changed roles and locked users take effect on the next request; REST and OData use the scopes in the token until it expires (`tokenTtlSeconds`).
- **Security**: the token is in an HttpOnly, SameSite=Strict cookie, and every POST needs a CSRF token. Behind the approuter the `Authorization` header is used.
- `/` opens the Fiori app, or the console if there is none. The browser loads tabler.io, its icons and htmx from cdn.jsdelivr.net (pinned, with integrity hashes).

## File storage

Archive files (`.mtar`), descriptors and documents per tenant, optionally in a folder and linked to an archive.

- An `.mtar` linked to an archive must match its SHA-256 checksum. Registering an archive with its file in the console fills in name, size and checksum.
- Read may list and download, Deploy may upload and delete own files, Manage may delete any file. Uploads, downloads and deletes are audited.
- With `storage=memory` files are kept in memory; with every other storage, MongoDB included, they are on disk in `fileStorageDir/<tenant>/`. Several instances need a shared volume. On Cloud Foundry the container disk is lost on restart, so bind a volume service.
- Deleting an archive keeps its files. Offboarding a tenant removes them. Files are not part of the tenant quotas.

## Permissions

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read archives, solutions, operations, subscriptions, files and key figures | Viewer |
| Deploy | register archives, deploy, update, subscribe, abort operations, upload files (includes Read) | Deployer |
| Manage | undeploy, unsubscribe, delete archives and any file, demo content, housekeeping (includes Deploy) | SolutionManager |
| Admin | users, roles, audit log and tenants | Administrator |

The same scopes and roles are defined for XSUAA in `approuter/xs-security.json` (role collections `SolutionLifecycleViewer`, `SolutionLifecycleDeployer`, `SolutionLifecycleSolutionManager`, `SolutionLifecycleAdministrator`).

## Multi tenancy

Every tenant has its own archives, solutions, operations, subscriptions, users and roles. The tenant comes from the token (the `zid` claim with XSUAA), never from a header or a parameter. The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a plan and a first administrator, suspends them (no sign-in, tokens stop working) and offboards them (all data is removed).

| Plan | Solutions | Subscriptions | Users |
|---|---|---|---|
| free | 5 | 5 | 5 |
| standard | 100 | 100 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant. On SAP BTP `xs-security.json` uses `tenant-mode: dedicated`: subscribing other subaccounts through the SaaS registry (`shared` mode with its callbacks) is not included.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- Without `jwtSecret` the service uses a random secret per start: tokens end with the process and do not work across instances. Set the secret (at least 32 characters) and the first administrator's password through the environment or the `solution-lifecycle-config` service, never in `default.json`.
- Every change is recorded in the audit log.

## API

REST under `/api/v1/slm`. Every call goes through the OData engine, so validation and authorization are the same. Lists take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path | |
|---|---|---|
| GET/POST/PUT/PATCH/DELETE | `/mta-archives`, `/tenants`, `/users`, `/roles` | |
| GET, POST, PUT, DELETE | `/mtas` | deploy, update, undeploy: 202 with the operation |
| GET, POST, DELETE | `/subscriptions` | subscribe, unsubscribe: 202 with the operation |
| GET | `/provided-solutions`, `/operations`, `/operations/{id}/logs`, `/mtas/{id}/operations`, `/logs` | |
| POST | `/operations/{id}/poll`, `/operations/{id}/abort` | |
| GET, POST, DELETE | `/files`, `/files/{id}`, `/files/{id}/content` | upload: raw body, `?fileName=…&folder=…&archiveId=…` |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta` | |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` | |

OData v4 under `/odata/v4/solution-lifecycle`: the sets MtaArchives, Mtas, MtaOperations, MtaSubscriptions, ProvidedSolutions, Tenants, Users, Roles and LogEntries, the singleton Statistics and the actions DeployMta, UpdateMta, UndeployMta, PollOperation, AbortOperation, SubscribeMta, UnsubscribeMta, RunHousekeeping, UnlockUser, PurgeLogs and SeedDemoData.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win: `backend/config/default.json`, then `SOLUTION_LIFECYCLE_<KEY>` environment variables (`jwtSecret` → `SOLUTION_LIFECYCLE_JWT_SECRET`), then `VCAP_SERVICES` (the service `solution-lifecycle-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8097 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| operationIntervalSeconds | 5 | how often the worker advances running operations |
| operationRetentionDays, logRetentionDays | 90, 30 | housekeeping of ended operations and the audit log |
| housekeepingIntervalSeconds, workerTenants | 300, [default] | the housekeeping worker |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| webConsole | true | the console under `/ui` |
| fileStorageDir, maxFileBytes | data/files, 33554432 | file storage; at most 256 MB per file, held in memory during a transfer |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |

## Tests

- Backend: `dub test --compiler=dmd` in `backend/` (unit tests and the end-to-end flows in `tests/`).
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-solution-lifecycle_3.0.0.mtar`. Create the MongoDB service first and set the JWT secret (see the comments in `mta.yaml`). For local approuter development, create `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -t uim-platform/solution-lifecycle .`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see LICENSE in the repository root.
