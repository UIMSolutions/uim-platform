# Automation Pilot Service

Automation of routine operations in the style of SAP Automation Pilot. **Commands** are built from steps, are grouped in
**catalogs** and run as **executions**. A command can wait for an approval from a second person (four eyes). It can run
on a **schedule** or be started by an **event trigger**. Technical clients call the API through **service accounts**.

The service has three parts:

- a D / vibe.d backend with hexagonal (clean) architecture: OData V4, REST, a CLI and a GtkD GUI;
- an SAP Fiori 3 / OpenUI5 frontend in English and German;
- an approuter for SAP BTP (XSUAA).

## Features

- **Catalogs and commands.** Commands have inputs (string, number, boolean, secret, json), steps and outputs, all
  written in JSON. The step kinds are `echo`, `http`, `condition`, `command` (a nested command, up to 5 levels deep),
  `approval` and `fail`. Steps can set retries and `onError: continue`.
  - Built-in catalogs: *Utilities* (echo, health check, notification, approval) and *Cloud Foundry Operations* (restart,
    scale, scale with approval, check and restart). Built-in commands can be run and copied, but not changed.
  - A catalog can be exported and imported together with its commands (format `uim.automationpilot.catalog/1`).
- **Expressions.** `$(.execution.input.x)`, `$(.steps.s.output.k)` and `$(.event.data.k)`. Conditions support `==`,
  `!=`, `<`, `<=`, `>`, `>=`, `&&` and `||`.
- **Executions.** Each execution keeps a snapshot of its command's definition and records every step: status,
  attempts, outputs and who approved it.
  - Statuses: running, waiting, succeeded, failed, cancelled, timedOut.
  - Approve or reject (four eyes), cancel, retry.
  - Secret inputs are masked and are removed once the execution has finished.
- **Input sets.** Saved inputs for repeated runs. Sensitive values are masked.
- **Schedules.** Run once (`runAt`) or on a recurring cron schedule (UTC). Schedules can be paused and resumed. The
  housekeeping worker runs the due schedules.
- **Triggers.** A published event starts a command when the trigger matches:
  - event type: exact, or a prefix ending in `*`;
  - source;
  - an optional condition.

  The trigger's input mapping passes event data to the command's inputs.
- **HTTP steps.** By default they are simulated: URLs containing `unhealthy`, `/fail` or `down` answer 503, all
  others 200. Set `allowOutboundHttp` to send real requests.
- **Service accounts.** A client id plus a hashed secret. The secret is shown once, when the account is created or
  the secret is rotated. Accounts get tokens from `POST /auth/token` with client credentials. They can hold scopes up
  to Configure, never Admin.
- **Built-in login, users and roles.**
  - Login with JWT (HS256), password change, lockout after failed logins.
  - Scopes: `Read`, `Execute`, `Design` (includes Execute), `Configure` (includes Design) and `Admin`.
  - Built-in roles: Viewer, Operator, Developer, AutomationManager, Administrator.
  - Behind the approuter, an XSUAA binding replaces the built-in login.
- **Multi-tenancy.** Every tenant has its own data. The provider tenant keeps the tenant registry: onboarding with the
  tenant's administrator, plan, individual limits and suspension. Plan quotas (commands / executions per day /
  schedules):

  | Plan | Commands | Executions per day | Schedules |
  |---|---|---|---|
  | free | 10 | 100 | 3 |
  | standard | 200 | 5,000 | 50 |
  | enterprise | unlimited | unlimited | unlimited |

- **Notifications and search.** Notifications cover failed executions, approvals waiting for you, failed schedules,
  expiring accounts, quotas, suspended tenants and changes made by others. The central search covers all objects.
  Both are answered in the caller's language (en or de).
- **Housekeeping.** Times out executions that pass their deadline, runs due schedules, removes executions older than
  `executionRetentionDays` and purges the audit log.

## Architecture

```
automation-pilot/
├── mta.yaml                 SAP BTP / Cloud Foundry: backend, approuter, XSUAA, MongoDB, config service
├── backend/                 D, uim-framework 26.12.1, vibe.d 0.10.7
│   ├── config/default.json  defaults (port 8137, storage, auth mode, policy)
│   ├── source/uim/platform/automation_pilot/
│   │   ├── domain/          entities (Catalog, Command, InputSet, Execution, Schedule, Trigger, ServiceAccount,
│   │   │                    Tenant, User, Role, LogEntry), enumerations, types (ids, scopes, cron, time),
│   │   │                    services (definitions, expressions, engine, roles), exceptions + en/de messages
│   │   ├── ports/           repositories, gateways (http, credentials), use case and service ports
│   │   ├── application/     use cases (automation, executions, tenants, housekeeping, IAM), services
│   │   │                    (catalog, statistics, search, notifications, demo data), DTOs
│   │   ├── persistence/     memory, file (JSON), SQLite and MongoDB repositories, mappers
│   │   ├── infrastructure/  configuration (env, VCAP_SERVICES), security (PBKDF2, JWT, XSUAA, secrets),
│   │   │                    clients (simulated / vibe.d HTTP gateway), workers (housekeeping), monitoring
│   │   └── presentation/    odata (EDM model, engine, $metadata), http (REST, auth, static UI), cli, gtk
│   └── tests/               flow tests over every storage
├── frontend/                OpenUI5 1.120 (Fiori 3): views, controllers, fragments, model, i18n (en, de), tests
└── approuter/               xs-app.json, xs-security.json (5 scopes, 5 role templates), default-env.json (git-ignored)
```

The OData EDM model ([presentation/odata/model.d](backend/source/uim/platform/automation_pilot/presentation/odata/model.d))
is the single description of the entity sets and actions. The OData endpoint, the REST API, the CLI and the GUI are all
built from it, so they authorize, validate and answer the same way.

### Frontend

The UI is a ToolPage with a ShellBar and side navigation.

- **Header:** central search with suggestions, notifications (polling, read state per user), help on the topic of the
  current page, and a user menu (profile, language en/de, settings for theme, density, start page and polling,
  password, sign-out).
- **Pages:**
  - Overview: KPIs, quotas, executions that need attention.
  - Catalogs.
  - Commands, and a command's page with tabs for its definition, executions, input sets, schedules and triggers.
  - Executions, and an execution's page with its steps, input and output, and details. Running and waiting executions
    refresh every 3 seconds.
  - Schedules & Triggers.
  - Service Accounts.
  - Administration: users, roles, tenants, audit log.
- Login comes first. The OData model is created after login, so every request carries the bearer token.

## API

| | Path |
|---|---|
| OData V4 | `/odata/v4/automation-pilot/` (`$metadata`; entity sets Catalogs, Commands, InputSets, Executions, Schedules, Triggers, ServiceAccounts, Tenants, Users, Roles, LogEntries, Statistics) |
| REST | `/api/v1/automation-pilot/<resource>` (catalogs, commands, inputsets, executions, schedules, triggers, accounts, tenants, users, roles, logs) |
| Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout`, `/auth/token` (client credentials) |
| UI | `/app/index.html` |
| Health | `/health` |

OData actions: ExecuteCommand, DecideExecution, CancelExecution, RetryExecution, PublishEvent, CopyCommand,
ExportCatalog, ImportCatalog, PauseSchedule, ResumeSchedule, RotateSecret, LoadBuiltInCatalog, RunHousekeeping,
UnlockUser, PurgeLogs, SeedDemoData.

REST operations:

```
POST /commands/{id}/execute {inputSetId, input, note}   → 201 execution      (Execute)
POST /executions/{id}/decision {decision, note}          approve | reject    (Execute)
POST /executions/{id}/cancel | /executions/{id}/retry                        (Execute)
POST /events {type, source, data}                        → 202 executions    (Execute)
POST /schedules/{id}/pause | /schedules/{id}/resume                          (Execute)
POST /commands/{id}/copy · GET /catalogs/{id}/export · POST /catalogs/import (Design)
POST /catalogs/builtin · POST /accounts/{id}/secret                          (Configure)
GET  /notifications · /search?q= · /statistics · /capabilities
```

Example: a monitoring tool raises an event with a service account.

```sh
TOKEN=$(curl -s -u "$CLIENT_ID:$SECRET" -d grant_type=client_credentials http://localhost:8137/auth/token | jq -r .access_token)
curl -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"type":"alert.app.down","source":"monitoring","data":{"app":"42","severity":"HIGH"}}' \
  http://localhost:8137/api/v1/automation-pilot/events
```

Errors are returned as `{"error": {code, message, requestId, target}}`, with the message in the caller's language
(`Accept-Language: de`).

## Build and run

```sh
cd backend
dub build                      # server   → build/uim-automation-pilot-platform-service
dub build --config=cli         # CLI      → build/uim-automation-pilot-cli
dub build --config=gui         # GtkD GUI → build/uim-automation-pilot-gui
dub test                       # unit and flow tests

AUTOMATION_PILOT_ADMIN_PASSWORD='Change-me-123' ./build/uim-automation-pilot-platform-service
# UI: http://localhost:8137/app/index.html  (user admin)

./build/uim-automation-pilot-cli seed
./build/uim-automation-pilot-cli execute echo text=hello
./build/uim-automation-pilot-cli executions --status=waiting
```

For local development without a login, set `AUTOMATION_PILOT_AUTH_MODE=open`.

Frontend tests: `/app/test/unit/unitTests.qunit.html` (QUnit). For the OPA journey at
`/app/test/integration/opaTests.qunit.html`, the backend must run in open mode with demo content.

Approuter (local): copy the credentials from `cf service-key` into `approuter/default-env.json` (git-ignored), then run
`npm install && npm start` (port 5000, forwards to `http://localhost:8137`).

SAP BTP: `mbt build && cf deploy mta_archives/uim-automation-pilot_1.0.0.mtar`.

## Configuration

Settings are applied in this order; each layer overrides the ones before it:

1. `config/default.json`
2. `config/<UIM_PROFILE>.json`
3. `AUTOMATION_PILOT_<KEY>` environment variables
4. `VCAP_SERVICES`: the user-provided service `automation-pilot-config`, plus a bound MongoDB
5. CLI/GUI options

| Key | Default | |
|---|---|---|
| `port` | 8137 | `PORT` on Cloud Foundry |
| `storage` | file | memory, file, sqlite, mongodb |
| `authMode` | jwt | open, jwt; an XSUAA binding always wins |
| `jwtSecret` | random per start | at least 32 characters; required with several instances |
| `adminUser` / `adminPassword` | admin / generated | created on the first start |
| `allowOutboundHttp` | false | http steps send real requests |
| `httpTimeoutSeconds` | 30 | |
| `housekeepingIntervalSeconds` | 60 | 0 = only on demand |
| `workerTenants` | ["default"] | tenants handled by the housekeeping worker |
| `executionRetentionDays` | 90 | finished executions |
| `logRetentionDays` | 30 | audit log |
| `accountExpiryWarningDays` | 14 | notification before a service account expires |
| `maxFailedLogins` / `lockSeconds` | 5 / 900 | lockout |

## License

Apache 2.0, see LICENSE.txt.
