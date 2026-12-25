# PostgreSQL Hyperscaler Option Service

Keeps the PostgreSQL instances of an organization: where they run, which applications use them and whether they are backed up and maintained. Modelled on PostgreSQL on SAP BTP, Hyperscaler Option. Part of the UIM platform.

A manager creates an **instance** from a **service plan** and activates it with its endpoint. To an instance belong **bindings** of applications, **database users**, **extensions**, one **backup policy**, one **maintenance window** and one set of **engine settings**. The service enforces their rules and state machines.

> The service records and governs this information. It does not call the hyperscaler or the databases: "start", "enable" or "record backup" record the state, they do not carry it out.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
postgres/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by POSTGRES_* variables and VCAP_SERVICES)
│   ├── docs/                the rules and state machines
│   ├── source/uim/platform/postgres/
│   │   ├── domain/          entities, enumerations and state machines, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, clock)
│   │   ├── application/     use cases, application services (statistics, notifications, search, demo data), DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
└── k8s/                     Kubernetes manifests (secret.example.yaml is a template)
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/postgres.md](backend/docs/postgres.md) for the rules.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

POSTGRES_JWT_SECRET=$(openssl rand -base64 48) POSTGRES_ADMIN_PASSWORD='change me now' \
  ./build/uim-postgres-platform-service
# http://localhost:8131/app/index.html  (user admin)
```

"Create demo content" on the overview fills an empty tenant with instances and everything that belongs to them. It needs a quota of at least 5 instances and 5 bindings (the standard plan or larger); the provider tenant is unlimited. With `POSTGRES_AUTH_MODE=open` the service runs without a login (development only).

The CLI works on the storage given by its options, for example the data file of the server:

```bash
./build/uim-postgres-cli seed --data-file=data/postgres.json
./build/uim-postgres-cli instances --status=active --data-file=data/postgres.json
./build/uim-postgres-cli activate sandbox --host=sandbox.db.example.com --data-file=data/postgres.json --lang=de
```

## Features

- **Service plans**: the largest memory, storage and number of connections of an instance, and whether it may run in several zones. Every tenant starts with Standard and Premium and maintains its own.
- **Instances**: hyperscaler (AWS, Azure, Google Cloud, Alibaba Cloud), region, engine version (13–17), size, endpoint and state; activate, start and stop. One page per instance with everything that belongs to it.
- **Bindings**: access of an application with a generated database user, an SSL mode and an optional expiry; connection details without a password; revoke.
- **Backup policies**: daily window, retention and location; record the result of a backup; overdue backups are reported.
- **Maintenance windows**: weekly window; begin and complete the maintenance, which plans the next one.
- **Database users**, **extensions** and **engine settings** of each instance.
- **Header**: central search, notifications (failures, overdue backups, instances without a backup, expiring bindings, quotas, locked users, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.
- **Administration**: users (create, lock, unlock, roles), roles (scopes), tenants and the audit log.

## Permissions

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read plans, instances, everything in them and key figures | Viewer |
| Operate | start and stop instances, record backups and maintenance, switch extensions, lock database users (includes Read) | DatabaseOperator |
| Manage | maintain plans, instances and everything in them, revoke bindings, demo content, housekeeping (includes Operate) | InstanceManager |
| Admin | users, roles, audit log and tenants | Administrator |

The same scopes and roles are defined for XSUAA in `approuter/xs-security.json` (role collections `PostgresViewer`, `PostgresDatabaseOperator`, `PostgresInstanceManager`, `PostgresAdministrator`).

## Multi tenancy

Every tenant has its own plans, instances, users and roles. The tenant comes from the token (the `zid` claim with XSUAA), never from a header or a parameter. The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a tenant plan and a first administrator, suspends them (no sign-in, tokens stop working) and offboards them (all data is removed).

| Tenant plan | Instances | Bindings | Users |
|---|---|---|---|
| free | 2 | 5 | 5 |
| standard | 25 | 250 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant. Expired and revoked bindings do not count.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- Without `jwtSecret` the service uses a random secret per start: tokens end with the process and do not work across instances. Set the secret (at least 32 characters) and the first administrator's password through the environment or the `postgres-config` service, never in `default.json`. Without a password, a random one is written to the log once.
- No passwords of databases are kept: neither for bindings nor for database users.
- Every change is recorded in the audit log.

## API

REST under `/api/v1/postgres`. Every call goes through the OData engine, so validation and authorization are the same. Lists answer `{"count": n, "resources": [...]}` and take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path |
|---|---|
| GET/POST/PUT/PATCH/DELETE | `/plans`, `/instances`, `/bindings`, `/configurations`, `/backup-policies`, `/db-users`, `/extensions`, `/maintenance-windows`, `/tenants`, `/users`, `/roles` |
| GET | `/instances/{id}/bindings`, `/configurations`, `/backup-policies`, `/db-users`, `/extensions`, `/maintenance-windows` |
| POST | `/instances/{id}/activate` (`host`), `/instances/{id}/start`, `/instances/{id}/stop` |
| POST | `/bindings/{id}/revoke` |
| POST | `/backup-policies/{id}/run` (`errorMessage`: the backup failed) |
| POST | `/db-users/{id}/lock`, `/db-users/{id}/unlock` |
| POST | `/extensions/{id}/enable`, `/extensions/{id}/disable` |
| POST | `/maintenance-windows/{id}/start`, `/maintenance-windows/{id}/complete` |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta`, `/logs` |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` |

OData v4 under `/odata/v4/postgres`: the sets Plans, Instances, Bindings, Configurations, BackupPolicies, DatabaseUsers, Extensions, MaintenanceWindows, Tenants, Users, Roles and LogEntries, the singleton Statistics and one action per operation above (ActivateInstance, RevokeBinding, RunBackup …). `frontend/localService/metadata.xml` is a copy of `$metadata`.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win: `backend/config/default.json`, then `POSTGRES_<KEY>` environment variables (`jwtSecret` → `POSTGRES_JWT_SECRET`), then `VCAP_SERVICES` (the service `postgres-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8131 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| bindingRetentionDays, logRetentionDays | 90, 30 | housekeeping of ended bindings and the audit log |
| housekeepingIntervalSeconds, workerTenants | 300, [default] | the background worker |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |

`POSTGRES_PERSISTENCE`, `POSTGRES_FILE_PATH`, `POSTGRES_MONGODB_URI` and `POSTGRES_MONGODB_DB` of version 1 are replaced by `POSTGRES_STORAGE`, `POSTGRES_DATA_FILE`, `POSTGRES_MONGO_URI` and `POSTGRES_MONGO_DATABASE`.

## Tests

- Backend: `dub test --compiler=dmd` in `backend/` (unit tests and the end-to-end flows in `tests/`; MongoDB with `POSTGRES_TEST_MONGO_URI`).
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-postgres_2.0.0.mtar`. Create the MongoDB service first and set the JWT secret (see the comments in `mta.yaml`). For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f backend/Dockerfile -t uim-platform/postgres .` in `postgres/`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see [LICENSE](LICENSE).
