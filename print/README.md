# UIM Print Service

A cloud print service in the style of the **SAP BTP Print Service**: business applications send documents to
**print queues**; each queue routes to a **printer**; a **print client** running next to the printers fetches the
pending **print tasks** of its printers, downloads the documents, prints them and reports the result.

| Part | Technology | Path |
|---|---|---|
| Backend | D, vibe.d 0.10, uim-framework 26.11.3 (`uim.service`), hexagonal / clean architecture | [backend/](backend/) |
| Frontend | SAP Fiori 3 / OpenUI5 1.120 (English, German) | [frontend/](frontend/) |
| Approuter | `@sap/approuter` with XSUAA | [approuter/](approuter/) |
| Deployment | MTA (SAP BTP Cloud Foundry), Kubernetes, container image | [mta.yaml](mta.yaml), [k8s/](k8s/), [backend/Dockerfile](backend/Dockerfile) |

Further documentation: [uml.md](uml.md) (class, component, state and sequence diagrams) and
[nafv4.md](nafv4.md) (NAF v4 architecture description).

---

## Concepts

| Resource | Purpose |
|---|---|
| **Print queue** | Address that applications print to. Routed to one printer. `active` (dispatched), `paused` (accepts tasks, holds them), `inactive` (refuses new tasks). One queue per tenant is the **default** — tasks without a queue go there. |
| **Printer** | Device reached by a print client over `ipp`, `ipps`, `lpd`, `raw-socket` (9100), `cups`, `usb` or `virtual`. Capabilities: supported formats, paper formats, color, duplex. |
| **Print client** | Agent next to the printers (SAP Print Client style). Authenticates with a **client token** `"<clientId>.<secret>"`; only a SHA-256 hash of the secret is stored, the token is shown once. |
| **Document** | Content as Base64 (size and SHA-256 checksum are computed) or an external storage URI. Expires after `documentRetentionDays` by default. |
| **Print task** | One document in a queue with copies, paper format, color, duplex, tray and priority (1 = highest). |

### Print task life cycle

```
pending ──fetch──▶ fetched ──▶ processing ──▶ printed
   ▲                 │  │          │
   │                 │  └──────────┴──▶ failed ──retry──▶ pending   (max. maxRetries of the queue)
   └──── release ────┘
pending | fetched | processing | failed ──cancel──▶ cancelled
```

### Business rules (enforced by the use cases, not by the adapters)

- Submitting checks the queue (not `inactive`), the document (exists, not expired) and the **capabilities** of the
  queue's printer: format supported, color and duplex only if the printer can.
- Only `pending` tasks can be changed; tasks being printed (`fetched`, `processing`) cannot be deleted.
- A failed task can be retried `maxRetries` times (per queue).
- Paused or printer-less queues are not dispatched; clients receive tasks by priority, then age.
- A client may only report on and download documents of tasks **it** fetched.
- References block deletes: a queue with open tasks, a printer used by a queue, a client that drives printers, a
  document used by open tasks. Deleting a queue removes its finished tasks.
- Document content, file name, MIME type and format are immutable after upload.
- **Ownership**: users with scope `Print` cancel, retry, edit and delete only their *own* tasks and documents;
  `Operate` (tasks) and `Manage` (documents) act on all of them.
- Housekeeping (worker, CLI, action) removes finished tasks after the queue's `retentionDays`, expired documents
  that no open task needs, audit log entries after `logRetentionDays`, and marks silent clients `inactive`.

---

## Identity and access management

Three authentication modes, chosen at start-up:

| Mode | When | Behaviour |
|---|---|---|
| `xsuaa` | An XSUAA binding exists in `VCAP_SERVICES` (always wins) | The approuter logs users in; the backend verifies its RS256 tokens and enforces scopes. |
| `jwt` | `authMode: "jwt"` | **Built-in login**: `POST /auth/login` checks user and password (PBKDF2-SHA256, 120 000 rounds, per-user salt) and issues **HS256 JWTs** with XSUAA-compatible claims (`sub`, `user_name`, `zid`, `scope[]`, `roles[]`, `locale`, `exp`, `jti`). Tokens are required on REST and OData; scopes are enforced. |
| `open` | `authMode: "open"` (default without config) | No authentication — local development only. Tenant from `X-Tenant-Id`, user from `X-User-Id`. |

Print clients never use user tokens — they authenticate with their client token on `/api/v1/print/client/*`.

### Scopes and roles

| Scope | Grants | Implies |
|---|---|---|
| `Read` | Read queues, printers, clients, documents, tasks, KPIs | — |
| `Print` | Upload documents, submit tasks, manage the **own** tasks and documents | Read |
| `Operate` | Cancel / retry / set status of all tasks, pause and resume queues, printer status | Print |
| `Manage` | Maintain queues, printers, print clients; issue client tokens; delete any document; demo content | Operate |
| `Admin` | Users, roles, the audit log | Read |

Built-in roles (identical to the role templates in [approuter/xs-security.json](approuter/xs-security.json)):
`Viewer`, `PrintUser`, `Operator`, `PrintManager`, `Administrator`. Administrators can create further roles from
any combination of scopes. Safeguards: built-in roles cannot be deleted, the Administrator role keeps all scopes,
and the **last active administrator** can neither be deleted, locked nor lose the `Admin` scope (also not
indirectly through a role change).

### Login flow (`jwt` mode)

1. On first start the service creates the user `admin` (`adminUser`) with `adminPassword` or — if empty — a
   generated password that is logged **once**. Change it right away.
2. The Fiori app asks `GET /auth/config`; if `loginRequired`, it shows the login dialog (with language choice).
3. `POST /auth/login` → `access_token`; the app keeps it per browser tab (`sessionStorage`), sends it as
   `Authorization: Bearer …` and logs in again shortly before it expires.
4. Five failed logins lock the account for 15 minutes (`maxFailedLogins`, `lockSeconds`); administrators can
   unlock it. Unknown users and wrong passwords answer identically and take the same time.
5. Users change their profile (`PATCH /auth/me`) and password (`POST /auth/password`) in the user menu.

Set a fixed `jwtSecret` (≥ 32 characters) in production — without it a random secret is used and tokens die with
the process.

### Audit log

Security, administration, configuration, printing and client events are written as structured log lines and into
the persistent audit log (`LogEntries`, Admin only): event type, subject, actor, category, severity and details —
never passwords, tokens or document contents. Client heartbeats are audited only when the client's state changes.

---

## Internationalization (English, German)

- **UI**: [frontend/i18n/i18n.properties](frontend/i18n/i18n.properties) and
  [i18n_de.properties](frontend/i18n/i18n_de.properties) (same keys). Language switch in the shell bar and the login
  dialog; for signed-in users the language of the profile wins.
- **Backend messages**: every business error is a message key with arguments; the catalog in
  [messages.d](backend/source/uim/platform/print/domain/exceptions/messages.d) has English and German texts (a unit
  test checks both are complete). REST, OData, the client API and the CLI answer in the language of
  `Accept-Language` / `sap-language` (CLI: `--lang=de` or `LANG=de_DE…`), e.g.
  `Drucker 'label-printer' unterstützt das Format 'text' nicht`.

---

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | In process | Tests, demos — lost on exit |
| `file` | One JSON snapshot (`dataFile`), batched writes | Development; shared by server, CLI and GUI |
| `sqlite` (`database`) | One SQLite file (`databaseFile`), transactions | Single node, larger data |
| `mongodb` | MongoDB (`mongoUri`, `mongoDatabase`) | Several instances, Kubernetes, SAP BTP |

All four implement the same document store port; repositories, use cases and adapters do not change. A bound
MongoDB service (`VCAP_SERVICES`, label/tag `mongodb`) provides the URI automatically. Document contents are stored
with the documents — size the storage accordingly (`maxDocumentBytes`, default 8 MiB per document).

---

## Project layout

```
print/
├── mta.yaml                      MTA: backend + approuter + XSUAA + MongoDB + config service
├── approuter/                    xs-app.json, xs-security.json, default-env.json (local, git-ignored)
├── k8s/                          configmap, deployment (+PVC), service, secret.example
├── frontend/                     OpenUI5 app: Component.js, manifest.json, view/, controller/, fragment/,
│                                 model/, i18n/, localService/metadata.xml, test/ (QUnit, OPA5)
└── backend/
    ├── dub.sdl                   configurations: defaultRun (server), cli, gui, defaultTest
    ├── config/default.json       defaults (overridden by PRINT_* env and VCAP_SERVICES)
    ├── tests/print_flows.d       end-to-end flows through the composition root
    └── source/
        ├── app.d  cli.d  gui.d   entry points
        └── uim/platform/print/
            ├── domain/           entities, types (ids, scopes, time, network), enumerations,
            │                     exceptions + en/de catalog, services (lifecycle, formats, roles)
            ├── ports/            usecases, services, repositories, storages, gateways, messaging
            ├── application/      dtos, usecases (queues, printers, documents, clients, tasks,
            │                     client protocol, housekeeping, access, logging), services
            ├── persistence/      repositories, storages (memory, file, sqlite, mongodb), mappers, records
            ├── infrastructure/   configuration, security (JWT, PBKDF2, client tokens), i18n, logging,
            │                     monitoring, workers (housekeeping), clients (clock), container
            └── presentation/     odata (EDM model, engine), http (REST, client protocol, auth, health),
                                  web (Fiori app), cli, gui (GtkD)
```

---

## Build and run

Requirements: dmd 2.110+ or ldc 1.40+, dub, `libsqlite3-dev`, OpenSSL; GtkD 3 only for the GUI.

```bash
cd backend
dub build                      # server   → build/uim-print-platform-service
dub build --config=cli         # CLI      → build/uim-print-cli
dub build --config=gui         # desktop  → build/uim-print-gui (GTK 3)
dub test                       # unit tests of every module + end-to-end flows
```

### Local development

```bash
cd backend
./build/uim-print-platform-service
# config/default.json: port 8120, storage file (data/print.json), authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8120/app/index.html   (sign in as admin; "Create Demo Content")
# OData:     http://localhost:8120/odata/v4/print/$metadata
# REST:      http://localhost:8120/api/v1/print/capabilities
# Health:    http://localhost:8120/health

# without login (development only), in SQLite
PRINT_AUTH_MODE=open PRINT_STORAGE=sqlite ./build/uim-print-platform-service

# MongoDB
PRINT_STORAGE=mongodb PRINT_MONGO_URI=mongodb://localhost:27017 ./build/uim-print-platform-service
```

### CLI

Uses the same container and storage as the server (point it at the same file, database or MongoDB):

```bash
C="./build/uim-print-cli --data-file=data/print.json"
$C help
$C seed                                          # demo content in an empty tenant
$C print invoice.pdf --queue=office --copies=2 --duplex
$C agent agent-hq                                # simulate a print client: fetch + report printed
$C tasks --status=failed
$C retry <task>    $C cancel <task>    $C pause office    $C resume office
$C client-token agent-hq                         # token for a real print client (shown once)
$C housekeeping    $C logs --severity=warning --lang=de
$C token admin     $C passwd admin '<new password>'    $C config
```

The model-driven generic commands (`sets`, `list`, `get`, `create`, `update`, `delete`, `invoke`) work on every
entity set.

### Container / Kubernetes / SAP BTP

```bash
# from print/
docker build -f backend/Dockerfile -t uim-platform/print .
docker run -p 8120:8120 -e PRINT_JWT_SECRET="$(openssl rand -base64 48)" \
  -e PRINT_ADMIN_PASSWORD='<initial password>' -v print-data:/data uim-platform/print

cp k8s/secret.example.yaml k8s/secret.yaml        # fill in, never commit
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-print_2.0.0.mtar
```

On BTP the XSUAA binding switches the backend to `xsuaa` mode and the approuter serves the Fiori app. Print clients
call the backend route directly (`/api/v1/print/client/…`); the approuter does not forward these paths.

---

## APIs

### OData v4 — `/odata/v4/print`

Entity sets `Queues`, `Printers`, `Clients`, `Documents`, `Tasks`, `Users`, `Roles`, `LogEntries` (read only) and
the singleton `Statistics`; `$metadata` with Fiori UI annotations, `$filter`, `$orderby`, `$top`, `$skip`,
`$search`, `$count`, `$select`, `$batch`. Unbound actions: `SubmitPrintJob`, `CancelTask`, `RetryTask`,
`SetTaskStatus`, `SetQueueStatus`, `SetPrinterStatus`, `IssueClientToken`, `RunHousekeeping`, `UnlockUser`,
`PurgeLogs`, `SeedDemoData`. Document contents and passwords are write-only.

### REST — `/api/v1/print`

| Method | Path | Purpose |
|---|---|---|
| GET/POST | `/{queues,printers,clients,documents,tasks,users,roles}` | List (OData query options) / create |
| GET/PUT/PATCH/DELETE | `/{resource}/{id}` | Read / change (partial) / delete |
| GET | `/logs`, `/logs/{id}` | Audit log |
| POST | `/print` | Upload a document **and** submit a task in one step |
| GET | `/documents/{id}/content` | The document (binary, its MIME type) |
| GET | `/queues/{id}/tasks`, `/documents/{id}/tasks`, `/clients/{id}/printers` | Children |
| POST | `/queues/{id}/pause` · `/resume` · `/deactivate` | Queue status (Operate) |
| POST | `/printers/{id}/status` `{status}` | Printer status (Operate) |
| POST | `/tasks/{id}/cancel` · `/retry` · `/status` `{status, errorMessage}` | Task life cycle |
| POST | `/clients/{id}/token` | Issue a client token (Manage) |
| POST | `/users/{id}/unlock`, `/logs/purge`, `/housekeeping`, `/demo-data` | Administration |
| GET | `/statistics`, `/capabilities`, `/meta` | KPIs and metadata |

```bash
curl -X POST localhost:8120/api/v1/print/print -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"fileName":"hello.txt","content":"aGVsbG8=","queueId":"office","copies":2}'
```

Errors: `{"error": {"code", "message", "requestId", "target"}}` with 400 / 401 / 403 / 404 / 409 / 413 / 422 / 500.

### Print client protocol — `/api/v1/print/client`

Header `Authorization: PrintClient <token>` (or `X-Print-Client-Token`), optional `X-Tenant-Id`.

| Method | Path | Purpose |
|---|---|---|
| POST | `/heartbeat` `{clientVersion, hostName, ipAddress, osType, osVersion, status, message}` | Alive; `status: "error"` reports a problem |
| GET | `/tasks?max=n` | Fetch pending tasks of the client's printers (they become `fetched`) with document metadata, printer address and a `contentUrl` |
| GET | `/documents/{id}` | Download the document of a fetched task |
| POST | `/tasks/{id}/status` `{status, errorMessage}` | `processing`, `printed`, `failed` or `pending` (release) |

### Auth and health

`GET /auth/config`, `POST /auth/login`, `GET|PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`;
`GET /health` and `/api/v1/health` (status, storage, security mode, housekeeping counters).

---

## Configuration

Precedence (lowest → highest): built-in defaults → `config/default.json` → `config/<UIM_PROFILE>.json` →
`PRINT_<KEY>` environment variables (`PRINT_STORAGE`, `PRINT_JWT_SECRET`, `PRINT_MAX_DOCUMENT_BYTES`, …) →
`VCAP_SERVICES` (user-provided service `print-config`, bound `mongodb`, `xsuaa`) → CLI options.

| Key | Default | Meaning |
|---|---|---|
| `port` / `host` | `8120` / `0.0.0.0` | Listener |
| `storage` | `memory` (`file` in default.json) | `memory`, `file`, `sqlite`/`database`, `mongodb` |
| `dataFile` · `databaseFile` | `data/print.json` · `data/print.db` | File / SQLite location |
| `mongoUri` · `mongoDatabase` | `mongodb://127.0.0.1:27017` · `uim_print` | MongoDB |
| `authMode` | `open` (`jwt` in default.json) | `open` or `jwt`; XSUAA binding wins |
| `jwtSecret` · `tokenTtlSeconds` | random · `3600` | HS256 secret (≥ 32 chars), token lifetime |
| `adminUser` · `adminPassword` | `admin` · generated | First administrator in `jwt` mode |
| `passwordIterations` · `minPasswordLength` | `120000` · `10` | PBKDF2 rounds, password policy |
| `maxFailedLogins` · `lockSeconds` | `5` · `900` | Temporary lock |
| `maxDocumentBytes` · `maxRequestBytes` | 8 MiB · 16 MiB | Decoded document size, HTTP body size |
| `documentRetentionDays` | `30` | Default expiry of new documents (0 = never) |
| `clientTimeoutSeconds` · `maxFetchTasks` | `300` · `20` | Silent client → inactive; tasks per fetch |
| `logRetentionDays` · `housekeepingIntervalSeconds` | `30` · `600` | Audit log retention, worker interval (0 = off) |
| `defaultTenant` · `defaultLanguage` | `default` · `en` | Tenant without header, message language |
| `apiPath` · `odataPath` · `frontendDir` | `/api/v1` · `/odata/v4/print` · `../frontend` | Paths (`frontendDir: ""` behind the approuter) |

`uim-print-cli config` prints the effective configuration with secrets masked.

---

## Tests

```bash
cd backend && dub test              # every module's unit tests + tests/print_flows.d
PRINT_TEST_MONGO_URI=mongodb://localhost:27017 dub test   # also the MongoDB backend
# frontend (served by the backend):
#   http://localhost:8120/app/test/unit/unitTests.qunit.html
#   http://localhost:8120/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

The end-to-end flows cover submit → fetch → download → report on memory, file and SQLite, capability and life
cycle rules, ownership, the built-in login (locks, last administrator), the OData engine with scope enforcement and
German messages, housekeeping and the demo content.

## License

Apache 2.0 — © 2018-2026 Ozan Nurettin Süel (UI Manufaktur).
