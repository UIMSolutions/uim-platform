# NAF v4 Architecture Description — UIM Print Service

Architecture description of the UIM Print Service following the NATO Architecture Framework v4 (NAF v4) grid.
Implementation: D/vibe.d backend ([backend/](backend/)), SAP Fiori 3 / OpenUI5 frontend ([frontend/](frontend/)),
approuter ([approuter/](approuter/)); deployment via [mta.yaml](mta.yaml), [k8s/](k8s/) and a container image.

| Item | Value |
|---|---|
| Architecture | UIM Print Service 2.0.0 |
| Purpose | Cloud printing for business applications: queues, printers, print clients, documents and print tasks, with identity and access management |
| Scope | One service per tenant set (multi-tenant data separation by tenant id) |
| Reference | SAP BTP Print Service concepts (print queue, print client, print task) |

## 1. Grid mapping

| NAF v4 view | Section | Content |
|---|---|---|
| C1 Capability taxonomy | 2 | Capabilities of the service |
| C2 Enterprise vision | 2 | Goals and constraints |
| C4 / L4 Processes | 3 | Printing, operating, administering |
| S1 / S4 Service taxonomy and functions | 4 | REST, OData, client protocol, auth |
| L2 / L3 Logical scenario and flows | 5 | Nodes and information exchanges |
| L7 Logical data model | 6 | Entities and relations |
| P1 / P2 Resource types and structure | 7 | Software components |
| P4 / P5 Physical deployment | 8 | BTP, Kubernetes, container |
| A8 Standards | 9 | Protocols and formats |
| Security | 10 | Authentication, authorization, data protection |
| Decisions | 11 | Architecture decisions |

## 2. Capability viewpoint

### C1 — Capability taxonomy

```
Print Service
├── Print queue management
│   ├── maintain queues, route to a printer, default queue per tenant
│   └── operate: pause (hold), resume, deactivate
├── Printer registry
│   ├── protocols ipp, ipps, lpd, raw-socket, cups, usb, virtual
│   ├── capabilities: formats, paper formats, color, duplex
│   └── availability: online, offline, error, maintenance
├── Document management
│   ├── upload (Base64) or external storage URI; size and SHA-256 checksum
│   ├── format detection (PDF, PostScript, PCL, ZPL, PNG, JPEG, TIFF, text, HTML, raw)
│   └── expiry and download
├── Print task processing
│   ├── submit (with capability checks), one-step "print file"
│   ├── life cycle pending → fetched → processing → printed | failed | cancelled
│   └── retry within the queue's limit, priorities
├── Print client integration
│   ├── client registration, one-time tokens (hash stored)
│   ├── heartbeat, fetch by priority, document download, status reports
│   └── silent client detection
├── Identity and access management
│   ├── built-in login (JWT HS256) or SAP XSUAA (approuter)
│   ├── users, roles, scopes Read / Print / Operate / Manage / Admin
│   └── account locking, password policy, last-administrator protection
├── Audit and monitoring
│   ├── persistent audit log (categories, severities), structured logs
│   └── KPIs (statistics), health with housekeeping metrics
└── Internationalization: English and German (UI and messages)
```

### C2 — Enterprise vision

| Goal | Realisation |
|---|---|
| Print from cloud applications without exposing printers to the internet | Print clients on site poll the service (outbound HTTPS only) |
| One description for every channel | EDM model drives OData, REST, CLI and GUI through one engine |
| Run anywhere | Storage memory / file / SQLite / MongoDB behind one port; BTP, Kubernetes, container |
| Least privilege | Five scopes with implications, ownership rules, client tokens limited to own printers |
| Traceability | Every change audited with actor, subject and details (no secrets, no contents) |

## 3. Processes (C4 / L4)

| Process | Actor | Steps |
|---|---|---|
| Print a document | Business application, print user (`Print`) | upload document → submit task (queue or default) → capability checks → pending |
| Print on site | Print client (token) | heartbeat → fetch tasks of its printers → download → print → report printed / failed / release |
| Operate | Operator (`Operate`) | monitor tasks → retry failed, cancel, set status → pause / resume queues → printer status |
| Configure | Print manager (`Manage`) | maintain printers, queues, clients → issue client token (shown once) |
| Administer | Administrator (`Admin`) | users, roles, unlock accounts → audit log, purge |
| Housekeeping | Worker (system) | audit retention, finished tasks, expired documents, silent clients |

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Consumers | Authentication |
|---|---|---|---|
| OData v4 `/odata/v4/print` | Entity sets Queues, Printers, Clients, Documents, Tasks, Users, Roles, LogEntries, Statistics; 11 actions; `$metadata` with UI annotations, `$batch` | Fiori app, OData clients | Bearer (JWT / XSUAA) |
| REST `/api/v1/print` | CRUD of all resources, `/print`, document download, life cycle operations, statistics | Business applications, scripts | Bearer (JWT / XSUAA) |
| Print client protocol `/api/v1/print/client` | heartbeat, tasks, documents, status | Print clients | `PrintClient <token>` |
| Auth `/auth` | config, login, me, password, logout | Fiori app | credentials → JWT |
| Health `/health` | status, storage, security, housekeeping | probes, monitoring | none |
| CLI `uim-print-cli` | generic entity commands + print commands | operators, automation | local (trusted) |
| GUI `uim-print-gui` | GtkD entity browser | operators | local (trusted) |

## 5. Logical / operational viewpoint (L2 / L3)

```mermaid
flowchart LR
  BA[Business application] -- "IE1 print request (document, options)" --> PS[Print Service]
  U[Users via Fiori app] -- "IE2 management, monitoring" --> PS
  PS -- "IE3 tasks + documents" --> PC[Print client on site]
  PC -- "IE4 heartbeat, status reports" --> PS
  PC -- "IE5 print data (IPP, LPD, raw socket, CUPS, USB)" --> PR[Printers]
  IDP[SAP XSUAA / built-in login] -- "IE6 tokens with scopes" --> PS
  PS -- "IE7 audit records" --> AL[(Audit log)]
```

| Exchange | Content | Protection |
|---|---|---|
| IE1 | document (Base64 / URI), queue, copies, options | TLS, bearer token, scope Print |
| IE2 | OData / REST calls | TLS, bearer token, scopes, CSRF (approuter) |
| IE3 | task metadata, printer address, document bytes | TLS, client token, only own printers' tasks |
| IE4 | client facts, task status | TLS, client token, only tasks fetched by the client |
| IE5 | print data | local network of the site |
| IE6 | JWT (HS256 / RS256) | signature, expiry |
| IE7 | event type, actor, subject, details | no passwords, tokens or document contents |

## 6. Logical data model (L7)

```mermaid
erDiagram
  TENANT ||--o{ PRINT_QUEUE : owns
  TENANT ||--o{ PRINTER : owns
  TENANT ||--o{ PRINT_CLIENT : owns
  TENANT ||--o{ PRINT_DOCUMENT : owns
  TENANT ||--o{ PRINT_TASK : owns
  TENANT ||--o{ USER_ACCOUNT : owns
  TENANT ||--o{ ROLE : owns
  TENANT ||--o{ LOG_ENTRY : owns
  PRINT_CLIENT ||--o{ PRINTER : drives
  PRINTER ||--o{ PRINT_QUEUE : serves
  PRINT_QUEUE ||--o{ PRINT_TASK : holds
  PRINT_DOCUMENT ||--o{ PRINT_TASK : printed_by
  ROLE }o--o{ USER_ACCOUNT : assigned
  PRINT_QUEUE { string id PK; string name; string status; string printerId FK; bool isDefault; int maxRetries; int retentionDays }
  PRINTER { string id PK; string protocol; string host; int port; string status; string clientId FK; string_list supportedFormats; bool colorCapable; bool duplexCapable }
  PRINT_CLIENT { string id PK; string status; long lastSeenAt; string tokenHash }
  PRINT_DOCUMENT { string id PK; string fileName; string mimeType; string format; string content; long sizeBytes; string checksum; long expiresAt }
  PRINT_TASK { string id PK; string queueId FK; string documentId FK; string status; int copies; int priority; int retryCount; string clientId; long finishedAt }
  USER_ACCOUNT { string id PK; string passwordHash; string_list roles; bool locked; long lockedUntil }
  ROLE { string id PK; string_list scopes; bool builtIn }
  LOG_ENTRY { string id PK; string category; string severity; string eventType; string subject }
```

Physical form: one document collection per entity (`prt.queues`, `prt.tasks`, …), records keyed by tenant and id,
flat JSON with the audit fields (`createdAt/By`, `updatedAt/By`).

## 7. Resource viewpoint (P1 / P2)

| Resource | Type | Realisation |
|---|---|---|
| Domain | D modules | `domain/` entities, lifecycle, formats, roles, en/de message catalog |
| Ports | D interfaces | `ports/` driving (use cases, client protocol) and driven (repositories, gateways, audit, unit of work) |
| Application | D classes | `application/` resource interactors, client protocol, housekeeping, access (IAM) |
| Persistence | D classes | `persistence/` generic document repository, mappers, storages memory / file / SQLite / MongoDB |
| Infrastructure | D classes | `infrastructure/` configuration, security, i18n, logging, worker, composition root |
| Presentation | D classes | `presentation/` OData engine + EDM model, REST, client protocol, auth, health, web, CLI, GUI |
| Framework | library | uim-framework 26.11.3 (`uim.service`: OData engine, document stores, token verification, CLI, GUI) |
| UI | OpenUI5 app | `frontend/` views, controllers, fragments, models, i18n en/de, QUnit/OPA5 tests |
| Approuter | Node.js | `@sap/approuter` with xs-app.json, xs-security.json |

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry) — `mta.yaml`

- `print-srv` (binary buildpack, 256 MB) with bound `print-xsuaa` (→ xsuaa mode), `print-mongodb`
  (shared storage, several instances possible) and `print-config` (runtime overrides).
- `print-approuter` serves the Fiori app from `resources/`, logs users in with XSUAA and forwards tokens to
  `print-srv`. Print clients use the backend route directly.

### Kubernetes — `k8s/`

- Deployment `print-service` (non-root, read-only root file system), ConfigMap `print-config`, Secret
  `print-secret` (JWT secret, admin password, MongoDB URI), Service on port 8120, PVC `print-data` for SQLite.
- One replica with SQLite/file; scale out with `PRINT_STORAGE=mongodb`.

### Container

Multi-stage image ([backend/Dockerfile](backend/Dockerfile)): `dlang2/ldc-ubuntu` build stage, `ubuntu:24.04`
runtime with server, CLI, configuration and the Fiori app; volume `/data`; health check on `/health`.

## 9. Standards profile (A8)

| Area | Standard |
|---|---|
| APIs | HTTP/1.1, JSON (RFC 8259), OData v4.0 (CSDL XML, JSON format, `$batch`) |
| Security | JWT (RFC 7519), HS256 / RS256 (RFC 7518), OAuth 2.0 via XSUAA, PBKDF2-HMAC-SHA256 (RFC 8018), SHA-256 |
| Data | Base64 (RFC 4648), MIME types (RFC 2046), ISO 8601 time stamps |
| Printing (clients) | IPP (RFC 8011), LPD (RFC 1179), raw socket 9100, CUPS; PDF, PostScript, PCL, ZPL |
| UI | SAP Fiori 3 design, OpenUI5 1.120, i18n properties (en, de) |
| Deployment | MTA 3.3, Kubernetes, OCI images |

## 10. Security and constraints

| Topic | Measure |
|---|---|
| Authentication | XSUAA (RS256) or built-in login (HS256, configurable TTL, fixed secret ≥ 32 chars in production); open mode only for development |
| Passwords | PBKDF2-SHA256 with random salt, 120 000 rounds (re-hash on login when raised), minimum length, not digits only |
| Brute force | temporary lock after 5 failures; identical answers and timing for unknown users |
| Authorization | entity set and action scopes in the engine; ownership and business rules in the use cases |
| Administration safety | built-in roles protected, last active administrator cannot be removed or demoted |
| Print clients | random 32-byte secrets, only SHA-256 hashes stored, shown once, revoked on re-issue, constant-time comparison; access limited to own printers' tasks |
| Data protection | documents expire (default 30 days) and are purged; passwords, tokens and contents never in rows or audit entries |
| Transport | TLS terminated by the platform (BTP router, ingress) |
| Limits | request body 16 MiB, document 8 MiB, page size 500, fetch size 20 |

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal / clean architecture with ports per use case | Business rules independent of HTTP, storage and UI; testable through the composition root |
| AD2 | One OData engine for OData, REST, CLI and GUI | Same validation, scopes and errors on every channel; the EDM model is the single description |
| AD3 | Document store port with four storages | Same code from tests (memory) to clusters (MongoDB) |
| AD4 | Built-in JWT login next to XSUAA | Standalone operation (Kubernetes, on-premise) with the same scopes as on BTP |
| AD5 | Pull-based print clients with own tokens | Printers stay behind the firewall; clients cannot act as users |
| AD6 | Task life cycle as a pure domain service | One place for transitions, retries and time stamps; used by users, operators and clients alike |
| AD7 | Message keys with an en/de catalog | Localized errors on every channel; completeness tested |
| AD8 | Contents stored as Base64 with checksum | Storage independent; integrity verifiable by clients |
