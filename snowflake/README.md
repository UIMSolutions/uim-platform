# Snowflake Connect Service

Keeps the Snowflake accounts of an organization that work with SAP Business Data Cloud (BDC): who requested them, what lives in them and which data products they receive. Part of the UIM platform.

A user requests an **account**; a manager processes and completes the request, which creates the account. In an account live **zero-copy connectors** to BDC, **warehouses**, **databases**, **data product shares** and **Snowflake roles**. Each has a state machine that the service enforces.

> The service records and governs this information. It does not call Snowflake or BDC: "start", "enroll" or "synchronize" record the state, they do not carry it out.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
snowflake/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by SNOWFLAKE_* variables and VCAP_SERVICES)
│   ├── docs/                the rules and state machines
│   ├── source/uim/platform/snowflake/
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

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/snowflake.md](backend/docs/snowflake.md) for the rules.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

SNOWFLAKE_JWT_SECRET=$(openssl rand -base64 48) SNOWFLAKE_ADMIN_PASSWORD='change me now' \
  ./build/uim-snowflake-platform-service
# http://localhost:8100/app/index.html  (user admin)
```

"Create demo content" on the overview fills an empty tenant with accounts, connectors, warehouses, databases, shares, roles and requests. It needs the standard plan or larger; the provider tenant is unlimited. With `SNOWFLAKE_AUTH_MODE=open` the service runs without a login (development only).

The CLI works on the storage given by its options, for example the data file of the server:

```bash
./build/uim-snowflake-cli seed --data-file=data/snowflake.json
./build/uim-snowflake-cli warehouses --status=started --data-file=data/snowflake.json
./build/uim-snowflake-cli complete req-finance --data-file=data/snowflake.json --lang=de
```

## Features

- **Accounts**: region, administrator, URLs, state. One page per account with everything in it. Suspending an account stops its warehouses. An account with running warehouses or active connectors or shares cannot be deleted; deleting an idle one removes what lives in it.
- **Provisioning requests**: pending → processing → completed (creates or links the account) or failed with a reason; the requester can cancel a pending one.
- **Zero-copy connectors**: enroll with a BDC tenant, revoke (revokes their shares, too).
- **Warehouses**: ten sizes with their credits per hour, auto suspend, auto resume, start and suspend.
- **Databases**: drop and restore within the retention (0–90 days).
- **Data product shares**: synchronize and revoke; shares not synchronized for a day are reported.
- **Snowflake roles**: privileges inside an account (not the roles of this service).
- **Header**: central search, notifications (errors, waiting requests, warehouses that never suspend, quotas, locked users, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.
- **Administration**: users (create, lock, unlock, roles), roles (scopes), tenants and the audit log.

## Permissions

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read accounts, everything in them, requests and key figures | Viewer |
| Operate | start and suspend warehouses, synchronize shares, create and cancel own requests (includes Read) | DataOperator |
| Manage | maintain accounts and everything in them, process requests, demo content, housekeeping (includes Operate) | AccountManager |
| Admin | users, roles, audit log and tenants | Administrator |

The same scopes and roles are defined for XSUAA in `approuter/xs-security.json` (role collections `SnowflakeViewer`, `SnowflakeDataOperator`, `SnowflakeAccountManager`, `SnowflakeAdministrator`).

## Multi tenancy

Every tenant has its own accounts, requests, users and roles. The tenant comes from the token (the `zid` claim with XSUAA), never from a header or a parameter. The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a plan and a first administrator, suspends them (no sign-in, tokens stop working) and offboards them (all data is removed).

| Plan | Accounts | Warehouses | Users |
|---|---|---|---|
| free | 2 | 5 | 5 |
| standard | 25 | 250 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- Without `jwtSecret` the service uses a random secret per start: tokens end with the process and do not work across instances. Set the secret (at least 32 characters) and the first administrator's password through the environment or the `snowflake-config` service, never in `default.json`. Without a password, a random one is written to the log once.
- Every change is recorded in the audit log.

## API

REST under `/api/v1/snowflake`. Every call goes through the OData engine, so validation and authorization are the same. Lists answer `{"count": n, "resources": [...]}` and take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path |
|---|---|
| GET/POST/PUT/PATCH/DELETE | `/accounts`, `/connectors`, `/warehouses`, `/databases`, `/shares`, `/roles` (inside the accounts), `/tenants`, `/users`, `/access-roles` (roles of this service) |
| GET/POST/DELETE | `/requests` |
| GET | `/accounts/{id}/connectors`, `/warehouses`, `/databases`, `/shares`, `/roles` |
| POST | `/accounts/{id}/activate`, `/accounts/{id}/suspend` |
| POST | `/connectors/{id}/enroll`, `/connectors/{id}/revoke` |
| POST | `/warehouses/{id}/start`, `/warehouses/{id}/suspend` |
| POST | `/databases/{id}/drop`, `/databases/{id}/restore` |
| POST | `/shares/{id}/sync`, `/shares/{id}/revoke` |
| POST | `/requests/{id}/process`, `/complete` (`resultAccountId`), `/fail` (`errorMessage`), `/cancel` |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta`, `/logs` |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` |

OData v4 under `/odata/v4/snowflake`: the sets Accounts, Connectors, Warehouses, Databases, Shares, SnowflakeRoles, ProvisioningRequests, Tenants, Users, Roles and LogEntries, the singleton Statistics and one action per operation above (ActivateAccount, StartWarehouse, CompleteRequest …). `frontend/localService/metadata.xml` is a copy of `$metadata`.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

### Changes from version 2

- Authentication is on by default (`authMode` is `jwt`).
- Lists answer `{count, resources}` instead of an array; `metadata` is JSON text.
- `/users` manages the users of this service; its roles are under `/access-roles`.
- States change along the state machines only. Warehouses are created `suspended`; starting, enrolling and synchronizing need an active account.
- The sources moved from `source/` to `backend/source/`.

## Configuration

Later sources win: `backend/config/default.json`, then `SNOWFLAKE_<KEY>` environment variables (`jwtSecret` → `SNOWFLAKE_JWT_SECRET`), then `VCAP_SERVICES` (the service `snowflake-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8100 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| requestRetentionDays, logRetentionDays | 90, 30 | housekeeping of finished requests and the audit log |
| housekeepingIntervalSeconds, workerTenants | 300, [default] | the background worker |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |

## Tests

- Backend: `dub test --compiler=dmd` in `backend/` (unit tests and the end-to-end flows in `tests/`, on memory, file and SQLite storage; MongoDB with `SNOWFLAKE_TEST_MONGO_URI`).
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-snowflake_3.0.0.mtar`. Create the MongoDB service first and set the JWT secret (see the comments in `mta.yaml`). For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f backend/Dockerfile -t uim-platform/snowflake .` in `snowflake/`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see [LICENSE](LICENSE).
