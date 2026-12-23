# Build Apps Service

A low-code service for web and mobile applications, part of the UIM platform. An application consists of pages made of UI components, data entities, connections to other systems and logic flows. The service checks an application, bundles it in a build and records which build is released.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
build-apps/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by BUILD_APPS_* variables and VCAP_SERVICES)
│   ├── docs/                bundle format and checks
│   ├── source/uim/platform/build_apps/
│   │   ├── domain/          entities, value types, enumerations, checker, bundler, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, cipher, clock)
│   │   ├── application/     use cases, application services, DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
└── source/                  the previous package, still referenced by the dub.sdl of the repository
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/builds.md](backend/docs/builds.md) for checks and bundles.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

BUILD_APPS_JWT_SECRET=$(openssl rand -base64 48) BUILD_APPS_ADMIN_PASSWORD='change me now' \
  ./build/uim-build-apps-platform-service
# http://localhost:8112/app/index.html  (user admin)
```

Run the dub commands one after the other: parallel builds share the dub cache and get in each other's way. "Create demo content" on the overview adds three sample applications.

With `BUILD_APPS_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-build-apps-cli seed
./build/uim-build-apps-cli check warehouse-picker --lang=de    # exit code 1 on errors
./build/uim-build-apps-cli build field-service --target=web
./build/uim-build-apps-cli bundle <build id> > field-service.json
```

## Features

- **Applications**: web, mobile or both, with version, languages, theme and global variables. Status draft, active, published or archived (read only).
- **Content**: pages (route, component tree), data entities (typed fields), connections (SAP BTP destination, OData, REST …) and logic flows (trigger, nodes). The palette of UI components is shared by all applications of a tenant.
- **Check**: finds what would break the application, such as unknown components, entities without fields and incomplete connections. Findings lead to the object.
- **Builds**: a build checks the application and, without errors, bundles its definition as one JSON document. It does **not** compile native iOS or Android packages. Deploying marks a build as the released one and publishes the application; no files are copied anywhere.
- **Project members** per application: owner, editor, tester, viewer.
- **Header**: central search, notifications (failed builds, applications not built since their last change, quotas, locked users, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.

## Permissions

What a user may do depends on the scopes of the roles and, inside an application, on the project role. Both must allow it. Administrators may change every application.

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read applications, components, builds and key figures | Viewer |
| Build | check and build applications (includes Read) | Tester |
| Design | create, change and deploy applications (includes Build) | Developer |
| Admin | users, roles, audit log and tenants | Administrator |

| Project role | May |
|---|---|
| owner | everything, including members and deletion |
| editor | design, build, deploy |
| tester | build |
| viewer | read |

## Multi tenancy

Every tenant has its own applications, components, builds, users and roles. The tenant comes from the token, never from a header or a parameter. The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a plan and a first administrator, suspends them (no sign-in, tokens stop working) and offboards them (all data is removed).

| Plan | Applications | Builds per day | Users |
|---|---|---|---|
| free | 5 | 20 | 5 |
| standard | 200 | 1,000 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- The credentials of connections are write-only. They are stored encrypted with `secretKey` and never appear in answers, bundles or the audit log. Addresses and headers that carry secrets are refused.
- **Keep the key.** Without `secretKey` the service generates one in `secretKeyFile`. If the key is lost, the stored credentials cannot be read any more. Set `secretKey` where the file system is not kept (Cloud Foundry) and with several instances.
- Every change is recorded in the audit log.

## API

REST under `/api/v1/build-apps`. Every call goes through the OData engine, so validation and authorization are the same. Lists take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path |
|---|---|
| GET/POST/PUT/PATCH/DELETE | `/applications`, `/pages`, `/ui-components`, `/data-entities`, `/data-connections`, `/logic-flows`, `/project-members`, `/tenants`, `/users`, `/roles` |
| GET | `/applications/{id}/pages` (and `data-entities`, `data-connections`, `logic-flows`, `project-members`, `app-builds`), `/applications/{id}/check` |
| POST | `/applications/{id}/build`, `/app-builds` (both start a build), `/app-builds/{id}/deploy`, `/app-builds/{id}/withdraw` |
| GET | `/app-builds`, `/app-builds/{id}`, `/app-builds/{id}/artifact` (the bundle) |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta`, `/logs` |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` |

OData v4 under `/odata/v4/build-apps`: the sets Applications, Pages, Components, DataEntities, Connections, Flows, Members, Builds, Tenants, Users, Roles and LogEntries, the singleton Statistics and the actions CheckApplication, StartBuild, DeployBuild, WithdrawBuild, RunHousekeeping, UnlockUser, PurgeLogs and SeedDemoData.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win: `backend/config/default.json`, then `BUILD_APPS_<KEY>` environment variables (`jwtSecret` → `BUILD_APPS_JWT_SECRET`), then `VCAP_SERVICES` (the service `build-apps-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8112 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| secretKey, secretKeyFile | , data/build-apps.key | key of the stored credentials (at least 32 characters) |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| buildRetentionDays, logRetentionDays | 90, 30 | housekeeping; deployed builds are kept |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |

## Tests

- Backend: `dub test --compiler=dmd` in `backend/`.
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-build-apps_3.0.0.mtar`. Create the MongoDB service first and set `secretKey` (see the comments in `mta.yaml`). For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f backend/Dockerfile -t uim-platform/build-apps .`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see LICENSE.txt.
