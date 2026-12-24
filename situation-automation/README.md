# Situation Automation Service

Detects business situations that need attention and resolves them: automatically where a rule applies, by a processor otherwise. Part of the UIM platform, modelled on SAP Intelligent Situation Automation.

A **situation template** describes one kind of situation: a delayed purchase order delivery, stock below the safety level, an overdue invoice. Source systems raise **situations** of active templates for a business object, with its **context data** (JSON). **Automation rules** compare a field of the situation with a value. The first matching active rule runs its **action** (e-mail, API call, webhook, workflow …) and may resolve the situation. Processors assign, resolve, escalate or dismiss the rest.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login, a server-rendered web interface and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
situation-automation/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by SITUATION_AUTOMATION_* variables and VCAP_SERVICES)
│   ├── docs/                automation rules and the situation lifecycle
│   ├── source/uim/platform/situation_automation/
│   │   ├── domain/          entities, enumerations, lifecycle, rule evaluation, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, clock)
│   │   ├── application/     use cases, application services (statistics, notifications, search, demo data), DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, web interface, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   ├── views/               Diet templates of the web interface
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
└── k8s/                     Kubernetes manifests (secret.example.yaml is a template)
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/situation-automation.md](backend/docs/situation-automation.md) for the automation rules.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

SITUATION_AUTOMATION_JWT_SECRET=$(openssl rand -base64 48) SITUATION_AUTOMATION_ADMIN_PASSWORD='change me now' \
  ./build/uim-situation-automation-platform-service
# http://localhost:8100/app/index.html  (user admin)
```

Run the dub commands one after the other: parallel builds share the dub cache and get in each other's way. "Create demo content" on the overview adds five templates with actions, rules and situations.

With `SITUATION_AUTOMATION_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-situation-automation-cli seed
./build/uim-situation-automation-cli situations --status=open
./build/uim-situation-automation-cli report late-delivery "PO 4500002000 late" --entity=4500002000 --context='{"delayDays": 1}'
./build/uim-situation-automation-cli resolve mat-900-001 --action=reorder-stock --message="Ordered by hand" --lang=de
./build/uim-situation-automation-cli rules --template=late-delivery
```

## Features

- **Situation templates**: name, category, default severity, business object type, source system, target time (`resolutionHours`) and labels. New templates are drafts. Situations can be raised for active templates only. Deactivating keeps the open situations. A template with open situations cannot be deleted.
- **Situations**: raised with a title, business object, context data (a JSON object), an optional severity (default: the template's) and processor. The due date follows from the target time. Lifecycle: open → in progress → resolved or dismissed; escalated in between; closed situations are read-only until they are reopened. Resolving can run an action. The housekeeping escalates overdue situations and removes closed ones after `situationRetentionDays`.
- **Automation rules**: per template, evaluated by priority. The condition compares a field (`severity`, `entityId`, `entityType`, `name`, `assignedTo` or a member of the context data) with a value: equals, contains, starts with, greater/less than, is (not) empty, or always. Numbers compare as numbers and severities by rank. The first matching active rule runs its action and, with "resolve automatically", closes the situation. "Apply rules" runs the automation again.
- **Actions**: notification, e-mail, API call, webhook, workflow, data update, approval or script, with a target and JSON parameters. API calls and webhooks need an http(s) URL, e-mails an address. An action used by rules cannot be deleted.
- **Key figures**: open, in progress, escalated, overdue, critical and unassigned situations, the automation rate, the average resolution time, rule executions and the quotas of the plan.
- **Header**: central search (situations, templates, rules, actions; users, roles and tenants for administrators), notifications (escalated, overdue and critical situations, situations assigned to the caller, quotas, locked users, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.
- **Administration**: users (create, lock, unlock, roles), roles (scopes), tenants and the audit log.
- **File storage**: upload, list by folder, download, rename, move and delete files per tenant, with limits per file (`maxFileBytes`) and per tenant (`maxTenantFileBytes`).
- **Web interface (tabler.io + htmx)** under `/ui`, in English and German: dashboard, situations, templates, rules, actions, files, users, a roles & rights matrix, the audit log and the profile.
  - The left sidebar (navigation) collapses to an icon rail, the right one (details, account, language, rights, notifications) closes completely. The state is kept in cookies; `Alt+[` and `Alt+]` toggle them. On small screens both are overlays.
  - A click on an entry opens it in the right sidebar. With **Process**, situations can be raised, assigned, started, escalated, resolved (with an action), dismissed and reopened, and rules applied. With **Manage**, templates, actions and rules can be created, changed and deleted, templates activated, and situations deleted. Buttons without the right are not shown, and the use cases check every request again.

## Permissions

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read situations, templates, rules, actions and key figures | Viewer |
| Process | raise, assign, resolve, escalate and dismiss situations, apply rules (includes Read) | SituationProcessor |
| Manage | templates, rules and actions, delete situations, demo content, housekeeping (includes Process) | AutomationExpert |
| Admin | users, roles, audit log and tenants | Administrator |

File storage: **Read** lists and downloads files. **Process** uploads files and changes or deletes the caller's own files. **Manage** changes and deletes every file.

The same scopes and roles are defined for XSUAA in `approuter/xs-security.json` (role collections `SituationAutomationViewer`, `SituationAutomationSituationProcessor`, `SituationAutomationAutomationExpert`, `SituationAutomationAdministrator`). Technical clients of source systems get Read and Process (`authorities`).

## Multi tenancy

Every tenant has its own templates, situations, rules, actions, users and roles. The tenant comes from the token (the `zid` claim with XSUAA), never from a header or a parameter. The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a plan and a first administrator, suspends them (no sign-in, tokens stop working) and offboards them (all data is removed).

| Plan | Situation templates | Active rules | Users |
|---|---|---|---|
| free | 3 | 10 | 5 |
| standard | 100 | 1,000 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant. `xs-security.json` keeps `tenant-mode: dedicated`, like the other services of the platform; tenants are separated by the registry of the service.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- Without `jwtSecret` the service uses a random secret per start: tokens end with the process and do not work across instances. Set the secret (at least 32 characters) and the first administrator's password through the environment or the `situation-automation-config` service, never in `default.json`.
- Every change is recorded in the audit log.

## API

REST under `/api/v1/situation-automation`. Every call goes through the OData engine, so validation and authorization are the same. Lists take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path |
|---|---|
| GET/POST/PUT/PATCH/DELETE | `/situation-templates`, `/situations`, `/situation-actions`, `/automation-rules`, `/tenants`, `/users`, `/roles` |
| GET | `/situation-templates/{id}/situations`, `/situation-templates/{id}/automation-rules` |
| POST | `/situation-templates/{id}/activate`, `/situation-templates/{id}/deactivate` |
| POST | `/situations/{id}/assign`, `/situations/{id}/resolve`, `/situations/{id}/dismiss`, `/situations/{id}/escalate`, `/situations/{id}/status`, `/situations/{id}/apply-rules` |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta`, `/logs` |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` |

OData v4 under `/odata/v4/situation-automation`: the sets SituationTemplates, Situations, SituationActions, AutomationRules, Tenants, Users, Roles and LogEntries, the singleton Statistics and the actions ActivateTemplate, DeactivateTemplate, AssignSituation, ResolveSituation, DismissSituation, EscalateSituation, SetSituationStatus, ApplyRules, RunHousekeeping, UnlockUser, PurgeLogs and SeedDemoData. Computed members: the figures of a template (situations, openSituations, rules, automationPercent), `overdue` and `nextStatuses` of a situation, the readable `condition` of a rule and the names of the referenced objects.

Files under `/api/v1/situation-automation/files`: `GET /files[?folder=…]`, `POST /files` (multipart field `file`, or the raw body with `?name=…&folder=…`), `GET`/`PATCH`/`DELETE /files/{id}`, `GET /files/{id}/content[?inline=true]`.

Web interface: `/ui` (login `/ui/login`). Sessions use an HttpOnly SameSite=Strict cookie with the token of the built-in login, or the Authorization header behind the approuter. Every POST checks a CSRF token. `/` redirects to `/ui`, and the Fiori app stays under `/app`.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win: `backend/config/default.json`, then `SITUATION_AUTOMATION_<KEY>` environment variables (`jwtSecret` → `SITUATION_AUTOMATION_JWT_SECRET`), then `VCAP_SERVICES` (the service `situation-automation-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8100 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| situationRetentionDays, logRetentionDays | 90, 30 | housekeeping of closed situations and the audit log |
| housekeepingIntervalSeconds, workerTenants | 300, [default] | the background worker (escalation of overdue situations, retention) |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |
| webPath | /ui | the tabler.io web interface (empty = off) |
| secureCookies | false | mark the web session cookies `Secure` (set behind HTTPS) |
| fileStore, fileDirectory | auto, data/files | file contents: auto (memory with storage memory, else filesystem), memory, filesystem |
| maxFileBytes, maxTenantFileBytes | 4 MiB, 512 MiB | file storage limits (0 = unlimited) |

## Tests

- Backend: `dub test --compiler=dmd` in `backend/` (unit tests and the end-to-end flows in `tests/`, on memory, file and SQLite storage).
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-situation-automation_3.0.0.mtar`. Create the MongoDB service first and set the JWT secret (see the comments in `mta.yaml`). For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f backend/Dockerfile -t uim-situation-automation-platform-service .`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see LICENSE in the repository root.
