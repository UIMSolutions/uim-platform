# NAF v4 Architecture Description — Integration Suite Service

| | |
|---|---|
| Architecture | UIM Integration Suite Service |
| Version | 2.0.0 |
| Scope | Backend (D, vibe.d, uim-framework), Fiori frontend (OpenUI5), approuter (XSUAA) |
| Purpose | Connect applications through integration flows, APIs, events and B2B partners, for many tenants |
| Viewpoints | NCV (capabilities), NSV (services), NOV (operations), NLV (logical), NPV (physical), NIV (information) |

This description follows the NATO Architecture Framework v4. It covers the views needed to understand, operate and
extend the service. Diagrams are in [uml.md](uml.md).

## 1. NAF v4 Grid Mapping

| Grid cell | View | Section |
|---|---|---|
| C1 | Capability taxonomy | 2 |
| C2 | Enterprise vision | 2 |
| S1 | Service taxonomy | 3 |
| S4 | Service definitions | 3 |
| L2 | Logical scenario (node connectivity) | 4 |
| L4 | Logical activities and roles | 4 |
| L7 | Logical data model | 5 |
| P2 | Resource structure (deployment) | 6 |
| A7 | Information assurance | 7 |
| Ar | Architecture decisions | 8 |

## 2. Capability View (NCV)

### C1 – Capability Taxonomy

```
Integration Suite
├── C1.1 Cloud integration
│   ├── C1.1.1 Integration packages (lifecycle draft → released → deprecated)
│   ├── C1.1.2 Integration flows (sender, mapping, steps, receiver; 15 adapter types)
│   ├── C1.1.3 Message mappings (8 message standards, rule lines)
│   └── C1.1.4 Deployment (runtime status, deployment errors, undeployed changes)
├── C1.2 Message processing and monitoring
│   ├── C1.2.1 Processing of messages by started flows
│   ├── C1.2.2 Message log (status, correlation, duration, attempts)
│   └── C1.2.3 Error handling (kept payload, retry, cancel)
├── C1.3 API management
│   ├── C1.3.1 API proxies with policies (lifecycle up to retired)
│   └── C1.3.2 API products (bundles, environments, OAuth scopes, quota)
├── C1.4 Event mesh
│   ├── C1.4.1 Publication to topics
│   ├── C1.4.2 Topic subscriptions with wildcards (* and >)
│   └── C1.4.3 Queues (capacity, retention, dead message queue, purge)
├── C1.5 B2B trading partner management
├── C1.6 Connectivity of other systems (webhooks, service accounts)
├── C1.7 Identity and access (built-in login, roles, scopes, XSUAA)
├── C1.8 Multi tenancy (registry, plans, quotas, suspension)
└── C1.9 Operations (notifications, search, statistics, audit log, housekeeping)
```

### C2 – Enterprise Vision

The service is the integration backbone of the UIM platform. Integration developers design flows and APIs once;
operators deploy, watch and repair them; applications send messages and events without knowing their receivers.
Every tenant works in isolation within the quotas of its plan. The service runs stand-alone (memory, JSON file,
SQLite) for development and on SAP BTP (MongoDB, XSUAA, approuter) in production.

## 3. Service View (NSV)

### NSOV-1 – Service Taxonomy

| Service | Interface | Consumers |
|---|---|---|
| S1 Integration content | OData V4 IntegrationPackages, IntegrationFlows, MessageMappings; REST packages, flows, mappings | Fiori UI, CLI, CI pipelines |
| S2 Message processing | REST `POST /flows/{id}/messages`, OData SendMessage | Applications, service accounts |
| S3 Message monitoring | OData MessageLogs, RetryMessage, CancelMessage; REST messages | Operators, monitoring systems |
| S4 API management | OData ApiProxies, ApiProducts; REST apis, products | API developers |
| S5 Event mesh | OData MessageQueues, TopicSubscriptions, PublishEvent, PurgeQueue; REST queues, subscriptions, events | Applications, operators |
| S6 B2B | OData TradingPartners; REST partners | Integration developers |
| S7 Webhooks | outbound JSON POST | External systems |
| S8 Identity | `/auth/*`, OData Users, Roles | Users, administrators, technical clients |
| S9 Tenancy | OData Tenants; REST tenants | Provider administrators |
| S10 Operations | `/notifications`, `/search`, `/statistics`, `/capabilities`, `/health`, OData LogEntries | Fiori header, administrators, monitoring |

### NSOV-2 – Service Definitions

| Service | Behaviour | Scope |
|---|---|---|
| S1 | Create, change and delete content; deploy and undeploy flows. A deprecated package or a missing sender or receiver endpoint refuses the deployment; a missing or inactive mapping ends in the runtime status `error`. | Read / Develop; deploy: Operate |
| S2 | A started flow processes the payload (at most 1 MB) and logs the message. Flows that are not started refuse messages. The daily message quota of the plan applies. | Operate |
| S3 | Failed messages keep their payload. A retry creates a new attempt and marks the old one as `retried`; a cancel discards the payload. | Operate; delete: Configure |
| S4 | API proxies move draft → published → deprecated → retired; a retired proxy cannot return. Products contain proxies; the plan limits the number of proxies. | Develop |
| S5 | A published event goes to the queues of all active subscriptions whose pattern matches the topic. A full queue passes the event to its dead message queue or discards it. | Operate; maintain: Develop |
| S6 | Trading partners with standard, identifier and agreements. | Develop |
| S7 | Events of S1–S5 are delivered to subscribed webhooks; three failures in a row mark a webhook as failing. | Configure |
| S8 | PBKDF2 password hashes, JWT bearer tokens, lockout after failed logins, client credentials for service accounts. | Admin (users, roles) |
| S9 | Onboarding creates the built-in roles and the tenant's administrator. Suspended tenants can neither sign in nor process messages. | Admin of the provider tenant |
| S10 | Notifications and search are computed per caller in their language. | Read |
| S11 | File storage of integration artifacts per tenant: virtual folders, optional package, SHA-256, audited downloads; deleted with the tenant. | Read; upload: Develop; delete: uploader or Configure |
| S12 | Web console (`/ui`, tabler.io + htmx, en/de) with collapsible left and right sidebars; role and right management (users, roles, rights matrix). | Read; actions by scope; access management: Admin |

## 4. Operational View (NOV)

### NOV-2 – Operational Node Connectivity

```
Business user ── browser ──► Approuter (XSUAA login) ──► Backend ──► MongoDB
                                                    │
Application / service account ── REST / OData ──────┤
                                                    └──► Webhook receivers (HTTPS, optional)
```

Locally the backend serves the Fiori app itself under `/app` and the tabler console under `/ui`, both with its built-in login.

### NOV-4 – Roles

| Role | Scopes | Typical person |
|---|---|---|
| Viewer | Read | Business user, auditor |
| Operator | Read, Operate | Integration operator on call |
| IntegrationDeveloper | Read, Operate, Develop | Integration and API developer |
| IntegrationManager | Read, Operate, Develop, Configure | Integration lead |
| Administrator | all, incl. Admin | Tenant administrator |

Scopes imply each other: Configure ⊃ Develop ⊃ Operate ⊃ Read. Service accounts never receive Admin.

## 5. Logical View (NLV)

### NLV-1 – Logical Data Model

| Entity | Key attributes | Relations |
|---|---|---|
| IntegrationPackage | name, version, vendor, category, tags, status | 1..n flows, mappings |
| IntegrationFlow | sender/receiver adapter and endpoint, steps, timeout, runtime status, deployed version, deployment error | package, mapping, n messages |
| MessageMapping | source/target standard and structure, rule lines, status | package, used by flows |
| MessageLog | status, sender, receiver, correlation id, size, duration, error, payload (while failed), attempt, retry links | flow |
| ApiProxy | base path, target endpoint, policies, tags, status | n products |
| ApiProduct | proxies, environments, OAuth scopes, quota per minute, public | n proxies |
| MessageQueue | capacity, max size, retention, dead message queue, counters | n subscriptions, queued events |
| TopicSubscription | topic pattern, status, matched counter | queue |
| TradingPartner | type, standard, identifier scheme and identifier, country, contact, agreements | — |
| Webhook | URL, events, delivery counters, failing | — |
| ServiceAccount | scopes, status, expiry, secret hash | — |
| TenantEntry | plan, status, limits, origin | provider registry |
| UserAccount, Role, LogEntry | identity and audit | per tenant |

Every record carries its tenant id; repositories always filter by it.

## 6. Physical View (NPV)

### NPV-1 – Physical Deployment

| Node | Technology | Notes |
|---|---|---|
| Approuter | Node.js, @sap/approuter | XSUAA login, routes `/odata`, `/api`, `/auth` to the backend |
| Backend | D (dmd/ldc), vibe.d 0.10.7, uim-framework 26.12.2 | port 8140 (`PORT` on Cloud Foundry), stateless with MongoDB |
| Database | MongoDB (BTP), SQLite, JSON file or memory | collections `isu.*` |
| Frontend | OpenUI5 1.120 (Fiori 3) | static files, served by the backend or the approuter |
| Console | tabler.io 1.0, htmx 2, Diet templates | rendered by the backend under `/ui` (`webConsole`) |
| File storage | filesystem (`fileStorageDir`) or memory | `<root>/<tenant>/<id>.bin` + `.json` metadata |
| Deployment | `mta.yaml` (`mbt build`, `cf deploy`), Dockerfile / Containerfile | config service `integration-suite-config` |

## 7. Information View (NIV)

| Concern | Measure |
|---|---|
| Authentication | XSUAA on BTP; otherwise built-in JWT (HS256, secret ≥ 32 characters) and client credentials |
| Authorization | Scopes checked by the OData engine for every entity set and action; REST and CLI use the same engine |
| Tenant isolation | Tenant from the token (`zid`); every repository call is tenant-scoped; quotas per plan |
| Payload protection | Payloads are kept only for failed messages and removed on retry, cancel or housekeeping |
| Secrets | Passwords and service account secrets are stored as PBKDF2 hashes; secrets are shown once; `default-env.json` is git-ignored |
| Audit | Configuration, operation, security and administration events go to the audit log (retention `logRetentionDays`) |
| Outbound traffic | Webhook deliveries are simulated unless `allowOutboundHttp` is set |

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal layers (domain, ports, application, persistence, infrastructure, presentation) | Business rules stay free of vibe.d, storage and UI concerns |
| AD-2 | One OData EDM model drives OData, REST and CLI | Identical authorization, validation and answers on every channel |
| AD-3 | Simulated runtime in the domain (`services/runtime.d`) | Deterministic processing for tests and demos; markers `simulate-error` and `simulate-timeout` reproduce failures |
| AD-4 | Failed messages keep their payload | A retry needs no resend by the sender; the payload is dropped as soon as it is no longer needed |
| AD-5 | Built-in login next to XSUAA | Runs stand-alone for development and on SAP BTP without code changes |
| AD-6 | Tenant registry in the provider tenant with plans and quotas | Multi tenancy without an external registry |
| AD-7 | Fiori app is the full design-time UI | One UI with the header functions (search, notifications, help, user menu) |
| AD-9 | A server-rendered tabler console (`/ui`) next to Fiori | Lightweight operations and access management without OpenUI5; same ports and scope checks; CSRF double submit, HttpOnly SameSite cookies |
| AD-10 | File storage as a driven port (`IFileStorage`) with memory and filesystem adapters | Binary artifacts stay out of the document stores; ids are validated so no path leaves the root |
| AD-8 | uim-framework pinned to 26.12.2 | `~main` no longer provides `IdTemplate` |
