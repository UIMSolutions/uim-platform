# NAF v4 Architecture Description — UIM Responsibility Management Service

This is the architecture description of the UIM Responsibility Management Service, organized along the grid of the
NATO Architecture Framework v4 (NAF v4). The implementation has three parts: a D/vibe.d backend ([backend/](backend/)),
an SAP Fiori 3 / OpenUI5 frontend ([frontend/](frontend/)) and an approuter ([approuter/](approuter/)). It is deployed
with [mta.yaml](mta.yaml), the manifests in [k8s/](k8s/), or a container image. The diagrams are in [uml.md](uml.md).

| Item | Value |
|---|---|
| Architecture | UIM Responsibility Management Service 2.0.0 |
| Purpose | Find the responsible agents of a business object: an organization of teams, members with RACI roles and functions; responsibility contexts, rules and definitions; agent determination with a log. Includes identity and access management |
| Scope | One service for a set of tenants (data is separated by tenant id) |
| Reference | SAP BTP Responsibility Management concepts (team category, team type, team, member function, responsibility context, rule, definition, agent determination) |

## 1. Grid mapping

| NAF v4 view | Section | Content |
|---|---|---|
| C1 Capability taxonomy | 2 | Capabilities of the service |
| C2 Enterprise vision | 2 | Goals and constraints |
| C4 / L4 Processes | 3 | Organizing, configuring, determining, administering |
| S1 / S4 Service taxonomy and functions | 4 | REST, OData, auth, health |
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
Responsibility Management
├─ C1 Organization management
│  ├─ C1.1 Team categories and types   classification of teams, unique codes
│  ├─ C1.2 Team hierarchy              parent teams without cycles, status (active / inactive / archived), scope
│  ├─ C1.3 Team membership             RACI roles, functions, validity periods
│  └─ C1.4 Member functions            approver, buyer, dispatcher, …
├─ C2 Responsibility configuration
│  ├─ C2.1 Contexts                    one per business object type, namespace
│  ├─ C2.2 Rules                       direct assignment, business rule (conditions), team based, hierarchical escalation; priorities
│  └─ C2.3 Definitions                 global / regional / site scope, validity, priority, functions
├─ C3 Agent determination
│  ├─ C3.1 Determination               by context or object type, with object attributes and RACI roles
│  ├─ C3.2 Simulation                  at any date, without a log entry
│  └─ C3.3 Determination log           outcome, deciding rule / definition / team, duration; retention
├─ C4 Identity and access management   built-in login (JWT), users, roles, scopes, XSUAA integration, lockout
├─ C5 Auditing and monitoring          audit log, KPIs, health, housekeeping metrics
└─ C6 Internationalization             English and German UI, messages and stored determination messages
```

### C2 — Enterprise vision

| Goal | Measure |
|---|---|
| One answer to "who is responsible?" for every application | One determination service for every business object type; applications only send the object |
| Responsibilities follow the organization | Rules point to teams, not people; membership changes take effect at once and validity periods plan them ahead |
| Regional and local differences without duplication | Definitions with global, regional and site scope; the most specific one wins |
| Nobody is left without an agent | Rule priorities, fallbacks (direct assignment), hierarchical escalation; "no agent" is logged as a warning and counted |
| Traceability | Every determination is logged with its deciding rule, definition and team; every change is in the audit log |
| Least privilege | Five scopes: Read, Determine (applications), Maintain (organization), Configure (responsibilities), Admin |

Constraints: the service runs on SAP BTP, on Kubernetes or standalone. Agents are user ids. Notifying the agents
(workflow, inbox) is left to the calling applications.

## 3. Processes (C4 / L4)

| Process | Actors | Steps |
|---|---|---|
| P1 Organize | Team manager (Maintain) | Define team categories, team types and functions; build the team hierarchy; add members with RACI role, function and validity; deactivate or archive teams |
| P2 Configure responsibilities | Responsibility manager (Configure) | Create a context per object type; add rules (conditions, teams, roles, functions, escalation) with priorities; scope them with regional or site definitions and validity periods |
| P3 Check | Responsibility manager, viewer (Read) | Simulate a determination for sample attributes, possibly at a future date, and inspect the deciding rule |
| P4 Determine | Business application (Determine) | Send context or object type, object id and attributes; receive the agents; the call is logged |
| P5 Monitor | Viewer, administrator | KPIs (determinations, determinations without agent), the determination log with filters, warnings in the audit log |
| P6 Administer | Administrator (Admin) | Users, roles and scopes; unlock accounts; review and purge the audit and determination logs |
| P7 Housekeeping | Worker (system) | Purge old audit and determination log entries, remove long-expired memberships, set expired definitions inactive |

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Consumers | Functions |
|---|---|---|---|
| S1 OData v4 | `/odata/v4/responsibility` ($metadata with UI annotations, $batch) | Fiori app, integration tools | CRUD of 12 entity sets, the Statistics singleton, 9 unbound actions (`DetermineAgents`, `SimulateDetermination`, `SetTeamStatus`, `SetRuleStatus`, …) |
| S2 REST | `/api/v1/responsibility` | Business applications, scripts, CI/CD | The same operations as resources; `POST /determine`, `POST /simulate`, status and children sub-resources |
| S3 Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout` | Fiori app, clients | Built-in login, profile, password |
| S4 Health | `/health`, `/api/v1/health` | CF / Kubernetes probes | Liveness, configuration summary, housekeeping metrics |
| S5 CLI / GUI | `uim-responsibility-cli`, GtkD browser | Administrators, scripts | All operations, including `determine` (exit code 3 without agent) and `simulate`, against the same storage |

All channels use one engine (`RspODataEngine` over the driving ports), so they behave the same way.

## 5. Logical / operational viewpoint (L2 / L3)

```
 [Browser: Fiori app]     ──HTTPS──▶ [Approuter (XSUAA)] ──HTTPS + JWT──▶ [Responsibility service]
 [Business application]   ──HTTPS + JWT (scope Determine)──────────────▶ [Responsibility service]
 [Script / CI]            ──HTTPS + JWT────────────────────────────────▶ [Responsibility service]
 [Responsibility service] ──▶ [Document store: memory | JSON file | SQLite | MongoDB]
 [Responsibility service] ──▶ [Structured log (stdout)]
```

| Exchange | From → To | Content | Protocol |
|---|---|---|---|
| IE1 | UI → service | Entity reads and writes, actions | OData v4 JSON over HTTPS, `Accept-Language` |
| IE2 | UI → auth | Credentials → access token | JSON over HTTPS |
| IE3 | Application → service | Determination request (context / object type, object id, attributes) → agents | JSON over HTTPS |
| IE4 | Approuter → service | Requests forwarded with the XSUAA token | HTTPS, `Authorization: Bearer` |
| IE5 | Service → store | Records (flat JSON documents per collection `rsp.*` and tenant) | In-process, file I/O, SQLite, MongoDB wire protocol |
| IE6 | Service → log | Audit events and service events | JSON lines |

## 6. Logical data model (L7)

| Entity | Key | Main attributes | Relations |
|---|---|---|---|
| TeamCategory | id | name, code (unique), description | has team types and teams |
| TeamType | id | name, code (unique), description | category; typed teams |
| Team | id | name, status, scope + scopeValue, email | team type, category, parent team (hierarchy) |
| TeamMember | id | userId, displayName, email, role (RACI), validFrom / validTo | team (composition), function? |
| MemberFunction | id | name, code (unique), status | members, rules, definitions |
| ResponsibilityContext | id | name, objectType (unique), namespace, status | rules, definitions, determinations |
| ResponsibilityRule | id | ruleType, status, priority, agents, roles, expression, maxLevels | context (immutable), team?, functions |
| ResponsibilityDefinition | id | status, scope + scopeValue, priority, validFrom / validTo | context (immutable), rule? (same context), team?, functions |
| DeterminationLog | id | objectType, objectId, callerApp, attributes, status, agents, agentDetails, evaluatedRules, messageKey + args, duration | context, rule?, definition?, team? |
| UserAccount | id (user name) | displayName, email, language, passwordHash, roles, lock state | roles |
| Role | id | name, scopes, builtIn | assigned to users |
| LogEntry | id | category, severity, eventType, subject, message, details | actor = createdBy |

Every entity also carries `tenantId`, `createdAt`, `createdBy`, `updatedAt` and `updatedBy`.

## 7. Resource viewpoint (P1 / P2)

| Component | Type | Responsibility |
|---|---|---|
| `domain/*` | D modules | Entities and their rules, the pure agent determination, the condition language, the team hierarchy, roles, EN/DE catalog |
| `ports/*` | D interfaces | Driving use case ports, driven repository, gateway, messaging and unit of work ports |
| `application/*` | D classes | Interactors (organization, configuration, determination, access, housekeeping) with authorization, cross-entity rules and auditing; statistics, capabilities, demo data |
| `persistence/*` | D classes | Generic document repository, compile-time entity mapping, batching file store, SQLite store, MongoDB store |
| `infrastructure/*` | D classes | Configuration layering, JWT issuing, PBKDF2 hashing, language middleware, audit trail, housekeeping worker, composition root |
| `presentation/*` | D classes | EDM model, OData engine and row builders, REST, auth, health, static Fiori app, CLI, GtkD GUI |
| `frontend/` | OpenUI5 app | Shell (side navigation, EN/DE switch, user menu), 5 pages (Overview, Organization, Responsibilities, Agent Determination, Administration), 10 maintenance dialogs, session model, i18n |
| `approuter/` | Node.js | XSUAA login, CSRF, routing to the service, serving the app on BTP |

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry): `mta.yaml`

* The module `responsibility-srv` is built with ldc2 and runs on the binary buildpack. It uses
  `RESPONSIBILITY_STORAGE=mongodb` and has a health check on `/health`.
* The module `responsibility-approuter` serves the frontend from `resources/` and forwards the token.
* Resources: `responsibility-xsuaa` (configured by `xs-security.json`: scopes Read, Determine, Maintain, Configure,
  Admin; five role templates and role collections), `responsibility-mongodb` (an existing service) and
  `responsibility-config` (a user-provided service with runtime overrides).

### Kubernetes: `k8s/`

* A ConfigMap holds the `RESPONSIBILITY_*` settings, and a Secret (from `secret.example.yaml`) holds the JWT secret,
  the admin password and the MongoDB URI.
* The Deployment runs as non-root with a read-only root filesystem, probes on `/health` and a PVC at `/data`. Use one
  replica with SQLite or file storage; with MongoDB it can scale out.

### Container

* `backend/Dockerfile` (identical to the Containerfile) builds in two stages: ldc build, then an Ubuntu runtime with
  libsqlite3, port 8118, a `/data` volume and a health check.

## 9. Standards profile (A8)

| Area | Standard |
|---|---|
| API | OData v4.0 (JSON format, CSDL XML, $batch), REST/JSON, HTTP/1.1 |
| UI | SAP Fiori 3 design (sap_fiori_3 theme), OpenUI5 1.120 |
| Security | OAuth 2.0 bearer tokens, JWT (RFC 7519), HS256 / RS256, PBKDF2 (RFC 8018), XSUAA scopes |
| Data | ISO 8601 dates and timestamps (UTC), JSON (RFC 8259), RACI responsibility model |
| i18n | BCP 47 language tags, `Accept-Language` / `Content-Language`, `.properties` resource bundles |
| Deployment | MTA (SAP), Kubernetes manifests, OCI container images |

## 10. Security and constraints

| Topic | Measure |
|---|---|
| Authentication | XSUAA (RS256) on BTP; otherwise the built-in login (HS256, `jwtSecret` ≥ 32 characters, TTL 1 h). The `open` mode is for development only, and the UI warns about it |
| Authorization | Scopes on entity sets and actions (engine) and again in every use case. Determining needs `Determine`, simulating only `Read`. Configure includes Maintain |
| Passwords | PBKDF2-HMAC-SHA256 (120 000 iterations, random salt), constant-time compare, rehash on login, policy of at least 10 characters and not only digits |
| Brute force | Accounts are locked temporarily after 5 failed logins (15 min); unknown users and wrong passwords get the same answer and timing |
| Administration safety | The last unlocked administrator cannot be removed, locked or lose Admin; no self-lock or self-delete; the scopes of the built-in Administrator role are fixed |
| Data protection | Responses never contain password hashes; the audit log carries ids and field names, never secrets; object attributes are kept only in the determination log, which is purged after `determinationRetentionDays`; long-expired memberships are deleted after `memberRetentionDays` |
| Input | Payloads are validated against the EDM (unknown or immutable properties); value rules for ids, codes, object types, user references, e-mail addresses, dates, conditions (parsed when saved); request limit 1 MiB |
| Secrets | `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored |
| Tenancy | Every record is keyed by tenant; the tenant comes from the token (`zid`) |

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal / clean architecture under `backend/source/uim/platform/responsibility/` | Business rules can be tested without HTTP or storage, and adapters can be replaced |
| AD2 | The agent determination is a pure domain function over a team directory port | The same code serves determinations, simulations at any date and unit tests; no storage or clock inside |
| AD3 | Definitions before unbound rules; the most specific scope first; the first step with agents decides | Regional and local rules override global ones predictably, and a rule bound by a definition only applies where that definition does |
| AD4 | A small condition language instead of scripts | Safe (no code execution), validated when saved, and readable by business users |
| AD5 | Failed determinations are logged before the error is answered | Operations can see misconfigured callers (unknown object types, inactive contexts) in the log and the KPIs |
| AD6 | Message keys with arguments in the determination log, rendered when read | One stored entry, readable in English and German |
| AD7 | One OData engine for OData, REST, CLI and GUI | Validation, authorization and messages are the same everywhere |
| AD8 | A generic document store (memory, file, SQLite, MongoDB) with compile-time entity mapping | One code path for four storages; a new attribute is persisted without mapping code |
| AD9 | Built-in JWT login next to XSUAA | Runs outside BTP with real users and roles; tokens use XSUAA-compatible claims |
| AD10 | uim-framework 26.11.3 (`uim.service`) | Shared OData engine, stores, security and CLI/GUI adapters across the platform modules |
