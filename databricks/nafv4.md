# NAF v4 Architecture Description — UIM Databricks Platform Service

This is the architecture description of the UIM Databricks Platform Service, organized along the grid of the NATO
Architecture Framework v4 (NAF v4). The implementation has three parts: a D/vibe.d backend ([backend/](backend/)), an
SAP Fiori 3 / OpenUI5 frontend ([frontend/](frontend/)) and an approuter ([approuter/](approuter/)). It is deployed
with [mta.yaml](mta.yaml), the manifests in [k8s/](k8s/), or a container image.

| Item | Value |
|---|---|
| Architecture | UIM Databricks Platform Service 2.0.0 |
| Purpose | Lakehouse platform management: workspaces, compute, notebooks, jobs and runs, Unity Catalog tables, SAP BDC data products and the ML model life cycle, with identity and access management |
| Scope | One service for a set of tenants (data is separated by tenant id); objects are grouped in workspaces |
| Reference | SAP Databricks / SAP Business Data Cloud concepts (workspace, cluster, SQL warehouse, job, Unity Catalog, data product, MLflow) |

## 1. Grid mapping

| NAF v4 view | Section | Content |
|---|---|---|
| C1 Capability taxonomy | 2 | Capabilities of the service |
| C2 Enterprise vision | 2 | Goals and constraints |
| C4 / L4 Processes | 3 | Developing, operating, governing data, administering |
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
Databricks Platform
├─ C1 Workspace management       provision, start / stop workspaces; regions, clouds, tiers, storage roots
├─ C2 Compute management
│  ├─ C2.1 Clusters              size / autoscaling, runtime, Photon, start / terminate / restart / resize, auto termination
│  └─ C2.2 SQL warehouses        type, size, cluster range, start / stop, auto stop, JDBC endpoint
├─ C3 Development                notebooks (paths, languages, revisions)
├─ C4 Orchestration
│  ├─ C4.1 Jobs                  task types, schedules, retries, timeouts, concurrency, parameters
│  └─ C4.2 Job runs              queueing, state reporting, cancel, repair, timeouts
├─ C5 Data governance
│  ├─ C5.1 Unity Catalog tables  managed / external tables and views, unique three-level names
│  └─ C5.2 SAP BDC data products zero-copy share into a target schema, synchronization
├─ C6 Machine learning           MLflow experiments, registered models, versions, stage transitions
├─ C7 Identity and access mgmt   built-in login (JWT), users, roles, scopes, XSUAA integration, lockout
├─ C8 Auditing and monitoring    audit log, KPIs, health, housekeeping metrics
└─ C9 Internationalization       English and German UI and messages
```

### C2 — Enterprise vision

| Goal | Measure |
|---|---|
| One place for the lakehouse objects of a business | Workspaces group compute, code, data and models; references never cross workspaces |
| Controlled cost of compute | Auto termination and auto stop; housekeeping stops idle compute; a stopped workspace stops everything |
| Reliable pipelines | Concurrency limits with queueing, retries (repair runs), timeouts |
| Governed data and models | Unique table names, immutable identities, production only through staging, scope-checked promotion |
| Least privilege | Five scopes (Read, Develop, Operate, Manage, Admin); the owner model for development objects |
| Traceability | Every change is in the audit log, with actor, subject and changed fields |

Constraints: the platform's control plane is simulated (no real Spark or cloud APIs), and the service runs on SAP BTP,
on Kubernetes or standalone.

## 3. Processes (C4 / L4)

| Process | Actors | Steps |
|---|---|---|
| P1 Develop a pipeline | Developer | Create a notebook, then a job (notebook task, cluster, schedule), then *Run Now*, then inspect the run, then repair it if needed |
| P2 Operate the platform | Operator | Start / stop clusters and SQL warehouses; run any job; report run states; cancel runs; sync data products |
| P3 Govern data | Developer, Platform Manager | Register tables (managed, external, view); add SAP data products and synchronize them |
| P4 Deliver a model | Data scientist (Developer), Operator | Experiment, then register the model, then move it to `staging` (owner), then to `production` (Operator), then register a new version (back to `none`) |
| P5 Administer | Administrator | Users, roles and scopes; unlock accounts; review and purge the audit log |
| P6 Housekeeping | Worker (system) | Time out overdue runs, terminate idle clusters, stop idle SQL warehouses, purge old runs and log entries |

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Consumers | Functions |
|---|---|---|---|
| S1 OData v4 | `/odata/v4/databricks` ($metadata with UI annotations, $batch) | Fiori app, BI and integration tools | CRUD of 13 entity sets, the Statistics singleton, 18 unbound actions |
| S2 REST | `/api/v1/databricks` | Scripts, CI/CD, other services | The same operations as resources and sub-resources (`/jobs/{id}/run`, `/clusters/{id}/start`, …) |
| S3 Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout` | Fiori app, clients | Built-in login, profile, password |
| S4 Health | `/health`, `/api/v1/health` | CF / Kubernetes probes | Liveness, configuration summary, housekeeping metrics |
| S5 CLI / GUI | `uim-databricks-cli`, GtkD browser | Operators, administrators | All operations, run locally against the same storage |

All channels use one engine (`DbxODataEngine` over the driving ports), so they behave the same way.

## 5. Logical / operational viewpoint (L2 / L3)

```
 [Browser: Fiori app] ──HTTPS──▶ [Approuter (XSUAA)] ──HTTPS + JWT──▶ [Databricks service]
 [Script / CI]        ──HTTPS + JWT──────────────────────────────────▶ [Databricks service]
 [Databricks service] ──▶ [Document store: memory | JSON file | SQLite | MongoDB]
 [Databricks service] ──▶ [Structured log (stdout)]
```

| Exchange | From → To | Content | Protocol |
|---|---|---|---|
| IE1 | UI → service | Entity reads and writes, actions | OData v4 JSON over HTTPS, `Accept-Language` |
| IE2 | UI → auth | Credentials → access token | JSON over HTTPS |
| IE3 | Approuter → service | Requests forwarded with the XSUAA token | HTTPS, `Authorization: Bearer` |
| IE4 | Service → store | Records (flat JSON documents per collection and tenant) | In-process, file I/O, SQLite, MongoDB wire protocol |
| IE5 | Service → log | Audit events and service events | JSON lines |

## 6. Logical data model (L7)

| Entity | Key | Main attributes | Relations |
|---|---|---|---|
| Workspace | id | name, region, cloudProvider, tier, status, url, storageRoot | contains every object below |
| Cluster | id | clusterType, state, sparkVersion, nodeType, numWorkers / autoscale, autoTerminationMinutes, photon, tags | workspace; used by jobs |
| SqlWarehouse | id | warehouseType, size, state, min / maxClusters, autoStopMinutes | workspace; used by SQL jobs |
| Notebook | id | path (unique in the workspace), language, format, content, revision | workspace; used by notebook jobs (path) |
| Job | id | status, taskType, notebookPath / entryPoint, schedule, retries, timeout, maxConcurrentRuns, parameters | workspace, cluster?, warehouse?, notebook? |
| JobRun | id | runNumber, state, trigger, attempt, retryOf, parameters, startedAt / endedAt | job (composition), workspace |
| DeltaTable | id | catalog.schema.table (unique), tableType, format, storageLocation, viewDefinition, columns | workspace |
| DataProduct | id | provider, sourceSystem, version, status, shareMode, targetCatalog.targetSchema, lastSyncAt | workspace |
| MlExperiment | id | name (workspace path), artifactLocation, lifecycleStage | workspace; referenced by models |
| MlModel | id | name, stage, latestVersion, source | workspace, experiment? |
| UserAccount | id (user name) | displayName, email, language, passwordHash, roles, lock state | roles |
| Role | id | name, scopes, builtIn | assigned to users |
| LogEntry | id | category, severity, eventType, subject, message, details | actor = createdBy |

Every entity also carries `tenantId`, `createdAt`, `createdBy` (the owner), `updatedAt` and `updatedBy`.

## 7. Resource viewpoint (P1 / P2)

| Component | Type | Responsibility |
|---|---|---|
| `domain/*` | D modules | Entities, value rules (identifiers, paths, cron, semver, locations), life cycles, roles, EN/DE catalog |
| `ports/*` | D interfaces | Driving use case ports, driven repository, gateway, messaging and unit of work ports |
| `application/*` | D classes | Interactors with authorization by data, cross-entity rules, auditing; statistics, capabilities, demo data |
| `persistence/*` | D classes | Generic document repository, compile-time entity mapping, batching file store, SQLite store, MongoDB store |
| `infrastructure/*` | D classes | Configuration layering, JWT issuing, PBKDF2 hashing, language middleware, audit trail, worker, composition root |
| `presentation/*` | D classes | EDM model, OData engine and row builders, REST, auth, health, static Fiori app, CLI, GtkD GUI |
| `frontend/` | OpenUI5 app | Shell (side navigation, EN/DE switch, user menu), 8 pages, 18 dialogs, session model, i18n |
| `approuter/` | Node.js | XSUAA login, CSRF, routing to the service, serving the app on BTP |

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry): `mta.yaml`

* The module `databricks-srv` is built with ldc2 and runs on the binary buildpack. It uses `DATABRICKS_STORAGE=mongodb`
  and has a health check on `/health`.
* The module `databricks-approuter` serves the frontend from `resources/` and forwards the token.
* Resources: `databricks-xsuaa` (configured by `xs-security.json`), `databricks-mongodb` (an existing service) and
  `databricks-config` (a user-provided service with runtime overrides).

### Kubernetes: `k8s/`

* A ConfigMap holds the `DATABRICKS_*` settings, and a Secret (from `secret.example.yaml`) holds the JWT secret, the
  admin password and the MongoDB URI.
* The Deployment runs as non-root with a read-only root filesystem, probes on `/health` and a PVC at `/data`. Use one
  replica with SQLite or file storage; with MongoDB it can scale out.

### Container

* `backend/Dockerfile` (identical to the Containerfile) builds in two stages: ldc build, then an Ubuntu runtime with
  libsqlite3, port 8104, a `/data` volume and a health check.

## 9. Standards profile (A8)

| Area | Standard |
|---|---|
| API | OData v4.0 (JSON format, CSDL XML, $batch), REST/JSON, HTTP/1.1 |
| UI | SAP Fiori 3 design (sap_fiori_3 theme), OpenUI5 1.120 |
| Security | OAuth 2.0 bearer tokens, JWT (RFC 7519), HS256 / RS256, PBKDF2 (RFC 8018), XSUAA scopes |
| Data | ISO 8601 timestamps (UTC), JSON (RFC 8259), Quartz cron, Semantic Versioning, Unity Catalog naming |
| i18n | BCP 47 language tags, `Accept-Language` / `Content-Language`, `.properties` resource bundles |
| Deployment | MTA (SAP), Kubernetes manifests, OCI container images |

## 10. Security and constraints

| Topic | Measure |
|---|---|
| Authentication | XSUAA (RS256) on BTP; otherwise the built-in login (HS256, `jwtSecret` ≥ 32 characters, TTL 1 h). The `open` mode is for development only, and the UI warns about it |
| Authorization | Scopes on entity sets and actions (engine), plus owner and scope checks by data (use cases) |
| Passwords | PBKDF2-HMAC-SHA256 (120 000 iterations, random salt), constant-time compare, rehash on login, policy of at least 10 characters and not only digits |
| Brute force | Accounts are locked temporarily after 5 failed logins (15 min); unknown users and wrong passwords get the same answer and timing |
| Administration safety | The last unlocked administrator cannot be removed, locked or lose Admin; no self-lock or self-delete; the scopes of the built-in Administrator role are fixed |
| Data protection | Responses never contain password hashes; the audit log carries ids and field names, never secrets or notebook sources; MongoDB credentials are masked in logs and `config` |
| Input | Payloads are validated against the EDM (unknown or immutable properties); value rules for ids, identifiers, paths, URLs, locations, cron, JSON; size limits (request 4 MiB, notebook 1 MiB) |
| Secrets | `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored |
| Tenancy | Every record is keyed by tenant; the tenant comes from the token (`zid`) |

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal / clean architecture under `backend/source/uim/platform/databricks/` | Business rules can be tested without HTTP or storage, and adapters can be replaced |
| AD2 | One OData engine for OData, REST, CLI and GUI | Validation, authorization and messages are the same everywhere |
| AD3 | A generic document store (memory, file, SQLite, MongoDB) with compile-time entity mapping | One code path for four storages; a new attribute is persisted without mapping code |
| AD4 | Built-in JWT login next to XSUAA | Runs outside BTP with real users and roles; tokens use XSUAA-compatible claims |
| AD5 | Owner model (Develop on your own objects, Manage / Operate on all) | Matches how data teams work; least privilege |
| AD6 | A simulated control plane (immediate state transitions) | Deterministic tests and demos without cloud resources; the life cycle rules still hold |
| AD7 | Queueing instead of rejecting runs beyond `maxConcurrentRuns` | Scheduled pipelines do not get lost; a finished run starts the next one |
| AD8 | A message catalog with keys and arguments in the domain | The same business message in English and German on every channel; the catalogs are checked for completeness by a test |
| AD9 | uim-framework 26.11.3 (`uim.service`) instead of the local service package | Shared OData engine, stores, security and CLI/GUI adapters across the platform modules |
