# NAF v4 Architecture Description — Automation Pilot Service

> This is the NATO Architecture Framework v4 (NAF v4) description of the UIM Platform Automation Pilot service. It
> covers:
>
> - catalogs of commands;
> - executions, with approvals (four eyes), retries and timeouts;
> - schedules and event triggers;
> - service accounts;
> - multi-tenancy with plan quotas.

---

## 1. NAF v4 Grid Mapping

| NAF View | Viewpoint | Section |
|---|---|---|
| **NCV**: Capability View | C1 Capability Taxonomy, C2 Enterprise Vision | §2 |
| **NSV**: Service View | NSOV-1 Service Taxonomy, NSOV-2 Service Definitions | §3 |
| **NOV**: Operational View | NOV-2 Operational Node Connectivity, NOV-4 Roles | §4 |
| **NLV**: Logical View | NLV-1 Logical Data Model | §5 |
| **NPV**: Physical View | NPV-1 Physical Deployment | §6 |
| **NIV**: Information View | NIV-1 Information Structure, security of the information | §7 |
| Architecture decisions | | §8 |

---

## 2. Capability View (NCV)

### C1 – Capability Taxonomy

```
Automation of operations
├── Content
│   ├── Catalogs (built-in, custom; export / import)
│   ├── Commands (inputs, steps, outputs; versions; copy)
│   └── Input sets (saved inputs, sensitive values masked)
├── Execution
│   ├── Run commands (manual, schedule, event, retry)
│   ├── Steps: echo, http, condition, nested command, approval, fail
│   ├── Retries, continue on error, timeouts
│   └── Four-eyes approvals (approve / reject)
├── Automation
│   ├── Schedules (once, cron; pause / resume)
│   └── Event triggers (type, source, condition, input mapping)
├── Integration
│   ├── OData V4 and REST API
│   └── Service accounts (client credentials, secret rotation)
├── Governance
│   ├── Users, roles, scopes (Read, Execute, Design, Configure, Admin)
│   ├── Audit log, notifications, central search
│   └── Tenants (plans, quotas, suspension)
└── Operation
    └── Housekeeping (timeouts, due schedules, retention)
```

### C2 – Enterprise Vision

Operations teams replace manual runbooks with tested, repeatable commands:

- Routine work (restart, scale, health checks, notifications) runs on demand, on a schedule or in reaction to an alert.
- Critical changes wait for a second person.
- Every run is traceable: who started it, with which input (secrets masked) and with which result.
- One installation serves many tenants, and each tenant's data is isolated from the others.

---

## 3. Service View (NSV)

### NSOV-1 – Service Taxonomy

| Service | Interface | Consumers |
|---|---|---|
| Content service | OData `Catalogs`, `Commands`, `InputSets`; REST `/catalogs`, `/commands`, `/inputsets` | Developers, UI, CI/CD |
| Execution service | OData `Executions`, actions `ExecuteCommand`, `DecideExecution`, `CancelExecution`, `RetryExecution`; REST `/commands/{id}/execute`, `/executions/…` | Operators, UI, monitoring |
| Event service | action `PublishEvent`; REST `POST /events` | Monitoring and alerting systems |
| Scheduling service | OData `Schedules`, `PauseSchedule`, `ResumeSchedule` | Operators |
| Identity service | `/auth/*` (login, token, password), `Users`, `Roles`, `ServiceAccounts` | Users, technical clients |
| Tenant service | `Tenants` (provider tenant) | Provider administrators |
| Insight service | `Statistics`, `/notifications`, `/search`, `LogEntries` | UI, administrators |

### NSOV-2 – Service Definitions

| Operation | Pre-condition | Effect |
|---|---|---|
| Execute command | Execute; tenant active; quota for executions per day not reached | An execution with a snapshot of the definition; steps run until the end, an approval or a failure |
| Decide | Execute; execution waiting; caller ≠ starter | Approval step approved (the execution continues) or rejected (it fails) |
| Cancel / retry | Execute; running or waiting (cancel), failed / cancelled / timed out (retry) | Execution cancelled / new execution with the same input (`retryOf`) |
| Publish event | Execute | Every active, matching trigger starts its command with the mapped input |
| Maintain content | Design; not built-in; command quota | Validated definition (JSON, expressions, declared inputs) |
| Rotate secret | Configure | New secret, shown once; the old one stops working |
| Housekeeping | Configure, or the worker | Timeouts, due schedules, retention of executions and log entries |

---

## 4. Operational View (NOV)

### NOV-2 – Operational Node Connectivity

```
 Operator / Developer ──HTTPS──► Approuter (XSUAA) ──► Automation Pilot backend ──► MongoDB
       (browser, Fiori UI)                               │        ▲
                                                         │        │ POST /events, /auth/token
 Monitoring / CI/CD ────────────HTTPS (service account)──┘        │
                                                         ▼
                                     Target systems (HTTP steps: CF API, webhooks, health endpoints)
```

### NOV-4 – Roles

| Role | Scopes | Typical tasks |
|---|---|---|
| Viewer | Read | Follow executions, see KPIs |
| Operator | Read, Execute | Run commands, approve, cancel, retry, publish events, pause schedules |
| Developer | + Design | Build commands, input sets, schedules, triggers; export / import |
| AutomationManager | + Configure | Service accounts, built-in catalog, housekeeping, delete executions |
| Administrator | + Admin | Users, roles, audit log, tenants (provider tenant) |
| Service account | up to Configure | Technical client (client credentials) |

---

## 5. Logical View (NLV)

### NLV-1 – Logical Data Model

| Entity | Key attributes | Relations |
|---|---|---|
| Catalog | id, name, version, labels, builtIn | 1 — n Command |
| Command | id, catalogId, name, version, parameters / steps / outputs (JSON), timeoutSeconds, deprecated | n — 1 Catalog; 1 — n InputSet, Execution, Schedule, Trigger |
| InputSet | id, commandId, values, sensitiveKeys | n — 1 Command |
| Execution | id, commandId, status, trigger, input, runtimeInput (cleared at the end), stepRuns, outputs, deadline, retryOf | n — 1 Command; optional InputSet, Schedule, Trigger |
| Schedule | id, commandId, kind, cron / runAt, status, nextRunAt, lastStatus | n — 1 Command |
| Trigger | id, eventType, source, condition, inputMapping, active, fired | n — 1 Command |
| ServiceAccount | id (client id), scopes, status, secretHash, expiresAt | — |
| Tenant | id, plan, status, limits, adminUser | provider tenant only |
| User, Role, LogEntry | identity, scopes, audit trail | per tenant |

Every entity carries `tenantId`, `createdAt/By` and `updatedAt/By`.

---

## 6. Physical View (NPV)

### NPV-1 – Physical Deployment

| Node | Technology | Notes |
|---|---|---|
| `automation-pilot-srv` | D / vibe.d binary (binary_buildpack), 256 MB | `/health` check; OData, REST, auth and housekeeping worker |
| `automation-pilot-approuter` | @sap/approuter (Node.js) | Serves the Fiori app; XSUAA login; CSRF |
| `automation-pilot-xsuaa` | XSUAA (application plan) | 5 scopes, 5 role templates |
| `automation-pilot-mongodb` | MongoDB (existing service) | Storage shared by several instances |
| `automation-pilot-config` | user-provided service | `jwtSecret`, `allowOutboundHttp`, retention … |

Locally, a single binary with file, SQLite or memory storage serves the UI at `/app`. Kubernetes manifests are in `k8s/`.

---

## 7. Information View (NIV)

| Information | Protection |
|---|---|
| Secret inputs (`type: secret`, sensitive keys of input sets) | Masked in every response; the runtime input of an execution is removed when it finishes |
| Service account secrets | PBKDF2 hash only; the plain secret is shown once; a hint (last characters) is kept |
| User passwords | PBKDF2 (120,000 rounds); lockout after 5 failed logins |
| Tokens | HS256 JWT of the built-in login, or XSUAA (RS256) behind the approuter |
| Tenant data | Every repository call is scoped by tenant; suspended tenants cannot sign in, and nothing of theirs runs |
| Audit | Configuration, operation and security events in the audit log (retention `logRetentionDays`) |

---

## 8. Architecture Decisions

1. **One EDM model.** The OData, REST, CLI and GUI interfaces are all derived from the same model. Scopes,
   validation and messages are therefore identical everywhere.
2. **Executions snapshot their definition.** Changing a command does not affect running or past executions.
   Retries reuse the snapshot.
3. **Synchronous engine with persisted state.** Steps run inside the request until the execution finishes, reaches
   an approval or fails. A waiting execution is resumed by the decision. Timeouts are enforced by the housekeeping
   worker, so no long-lived threads are needed.
4. **Simulated HTTP by default.** Safe for demos and tests. Real outbound calls are an explicit opt-in
   (`allowOutboundHttp`).
5. **Four eyes in the use case.** The decide use case rejects a decision by the person who started the execution,
   whatever the caller's scopes. Only trusted local callers (CLI) are exempt.
6. **Quotas per plan with per-tenant overrides.** They are checked in the use cases, so every interface enforces
   them.
7. **Secrets are write-only.** No interface returns stored secrets. Service account secrets cannot be recovered,
   only rotated.
