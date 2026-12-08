# NAF v4 Architecture Description — UIM Feature Flags Service

This is the architecture description of the UIM Feature Flags Service, organized along the grid of the NATO
Architecture Framework v4 (NAF v4). The implementation has three parts: a D/vibe.d backend ([backend/](backend/)),
an SAP Fiori 3 / OpenUI5 frontend ([frontend/](frontend/)) and an approuter ([approuter/](approuter/)). It is deployed
with [mta.yaml](mta.yaml), the manifests in [k8s/](k8s/), or a container image. The diagrams are in [uml.md](uml.md).

| Item | Value |
|---|---|
| Architecture | UIM Feature Flags Service 2.0.0 |
| Purpose | Separate deployment from release. Functions of applications are switched on and off per landscape, rolled out to some users first (identifiers, sticky percentages, attributes) and switched back without a deployment. Applications ask an evaluation API. Flag hygiene (expired and unused flags) and changes are reported as notifications. The service also covers identity and access management and an audit log |
| Scope | One service for a set of tenants (data is separated by tenant id). Service instances separate the landscapes of an application within a tenant |
| Reference | SAP BTP Feature Flags service (service instances, boolean and string flags with variations, direct delivery to identifiers, percentage delivery, evaluation API) |

## 1. Grid mapping

| NAF v4 view | Section | Content |
|---|---|---|
| C1 Capability taxonomy | 2 | Capabilities of the service |
| C2 Enterprise vision | 2 | Goals and constraints |
| C4 / L4 Processes | 3 | Configuring, releasing, evaluating, monitoring, cleaning up, administering |
| S1 / S4 Service taxonomy and functions | 4 | Evaluation API, REST, OData, auth, health |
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
Feature Flags Service
├─ C1 Flag configuration
│  ├─ C1.1 Service instances            one per application and landscape; environment (development … production)
│  ├─ C1.2 Flags                        boolean, string, number, JSON; 2–20 variations; default and off variation;
│  │                                    expiry date (temporary flags), owner, labels; copy to another instance
│  └─ C1.3 Targeting rules              identifiers, sticky percentage, attribute comparison (9 operators);
│                                       priority, enable / disable
├─ C2 Release control                   enable, disable, archive, restore
├─ C3 Evaluation
│  ├─ C3.1 Evaluation API               one flag or all flags of an instance for an identifier and attributes;
│  │                                    typed values; the reason (rule, default, off, archived, notFound)
│  ├─ C3.2 Evaluation console           the same call from the UI, shown as curl
│  └─ C3.3 Usage counting               evaluations per flag, matches per rule, last use
├─ C4 Flag hygiene and awareness        notifications (expired, expiring, unused flags, changes of others,
│                                       locked users, failed logins); key figures; central search
├─ C5 Identity and access management    built-in login (JWT), users, roles, scopes, XSUAA integration, lockout
├─ C6 Auditing and monitoring           audit log, health, housekeeping
└─ C7 Internationalization              English and German UI, messages and notifications
```

### C2 — Enterprise vision

| Goal | Measure |
|---|---|
| Release without risk | New code ships disabled. It is enabled per landscape, first for testers (identifiers) or a share of users (percentage), and switched off in one step |
| Consistent experience | Percentage rollouts are sticky: the bucket depends on flag name and identifier only, so a user keeps the answer while the share grows |
| Clear answers | Every evaluation names its reason and the rule that matched; the UI shows which rules serve which variation |
| Technical debt stays visible | Temporary flags have an expiry date. Expired, soon expiring and never evaluated flags appear as notifications and key figures |
| Confidence | The quick test on a flag and the evaluation console answer exactly as the application will |
| Traceability | Every change and state change is in the audit log; changes of others appear as notifications |
| Least privilege | Five scopes: Read, Evaluate (applications), Toggle (operators), Configure (flag managers), Admin |

Constraints:

* The service runs on SAP BTP, on Kubernetes, or standalone.
* Evaluation must be cheap: it reads the flag and its rules and counts in memory; the counters are written by the
  housekeeping.
* Flags of an archived state cannot be changed.

## 3. Processes (C4 / L4)

| Process | Actors | Steps |
|---|---|---|
| P1 Configure | Flag manager (Configure) | Create an instance per landscape; create a flag with variations, default and off variation, expiry date; add rules; copy a tested flag to the next landscape (it arrives disabled) |
| P2 Release | Operator (Toggle) | Enable the flag; widen the rules (more identifiers, higher percentage); disable it at once when something breaks |
| P3 Evaluate | Application, SDK (Evaluate) | `POST /evaluate/{instance}` with identifier and attributes; use the typed values |
| P4 Verify | Flag manager, operator | Quick test on a flag; the evaluation console with the same request as the application |
| P5 Monitor | Viewer (Read) | Key figures, notifications, recently changed and expired flags, evaluations per flag and matches per rule |
| P6 Clean up | Flag manager | An expired temporary flag is removed from the code and archived; archived flags serve their off variation |
| P7 Administer | Administrator (Admin) | Users, roles and scopes; unlock accounts; review and purge the audit log |
| P8 Housekeeping | Worker (system) | Write the evaluation counters to flags and rules, count expired flags, purge old audit log entries |

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Consumers | Functions |
|---|---|---|---|
| S1 Evaluation API | `GET /api/v1/feature-flags/evaluate/{instance}/{flag}`, `POST /api/v1/feature-flags/evaluate/{instance}` | Applications, SDKs, the evaluation console | One flag, or every (or selected) flag of an instance; typed values and reasons |
| S2 OData v4 | `/odata/v4/feature-flags` ($metadata with UI annotations, $batch) | Fiori app, integration tools | 6 entity sets, the Statistics singleton, 7 unbound actions (`SetFlagState`, `CopyFlag`, `EvaluateFlag`, `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`) |
| S3 REST | `/api/v1/feature-flags` | Scripts, CI/CD, the UI header | Resources; `/state` and `/copy` of flags; children; notifications and search; statistics, capabilities |
| S4 Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout` | Fiori app, clients | Built-in login, profile (with language), password |
| S5 Health | `/health`, `/api/v1/health` | CF / Kubernetes probes | Liveness, configuration summary, housekeeping metrics |
| S6 CLI / GUI | `uim-feature-flags-cli`, GtkD browser | Administrators, scripts | All operations against the same storage (`enable`, `evaluate`, `copy`, `notifications`, `search`, …) |

All channels use the driving ports, and management calls go through one OData engine, so they behave the same way.

## 5. Logical / operational viewpoint (L2 / L3)

```
 [Browser: Fiori app]      ──HTTPS──▶ [Approuter (XSUAA)] ──HTTPS + JWT──▶ [Feature Flags service]
 [Application / SDK]       ──HTTPS + JWT (scope Evaluate)────────────────▶ [Feature Flags service]
 [Script / pipeline]       ──HTTPS + JWT (Toggle / Configure)────────────▶ [Feature Flags service]
 [Feature Flags service]   ──▶ [Document store: memory | JSON file | SQLite | MongoDB]
 [Feature Flags service]   ──▶ [Structured log (stdout)]
```

| Exchange | From → To | Content | Protocol |
|---|---|---|---|
| IE1 | UI → service | Entity reads and writes, actions | OData v4 JSON over HTTPS, `Accept-Language` |
| IE2 | UI → service | Notifications, search, evaluation console | REST JSON over HTTPS |
| IE3 | UI → auth | Credentials → access token; profile and language | JSON over HTTPS |
| IE4 | Application → service | Identifier and attributes → variations, values and reasons | JSON over HTTPS |
| IE5 | Approuter → service | Requests forwarded with the XSUAA token | HTTPS, `Authorization: Bearer` |
| IE6 | Service → store | Records (flat JSON documents per collection `ffl.*` and tenant) | In-process, file I/O, SQLite, MongoDB wire protocol |
| IE7 | Service → log | Audit events and service events | JSON lines |

## 6. Logical data model (L7)

| Entity | Key | Main attributes | Relations |
|---|---|---|---|
| Instance | id | name, description, environment, labels | flags (0..n) |
| FeatureFlag | id | name (unique in the instance), description, type, state, variations, defaultVariation, offVariation, expiresAt, owner, labels, evaluationCount, lastEvaluatedAt | instance; rules (0..n) |
| Rule | id | name, description, ruleType, priority, enabled, variation, identifiers, percentage, attribute, operator, values, matchedCount, lastMatchedAt | flag (and its instance) |
| UserAccount | id (user name) | displayName, email, language, passwordHash, roles, lock state | roles |
| Role | id | name, description, scopes, builtIn | assigned to users |
| LogEntry | id | category, severity, eventType, subject, message, details | actor = createdBy |

Every entity also carries `tenantId`, `createdAt`, `createdBy`, `updatedAt` and `updatedBy`. These are computed when
a row is read:

* the flag counts of an instance;
* whether a flag is enabled, temporary or expired, its instance name, rule count and pending evaluations;
* the summary of a rule;
* the notifications and the key figures.

## 7. Resource viewpoint (P1 / P2)

| Component | Type | Responsibility |
|---|---|---|
| `domain/*` | D modules | Entities and their rules; names and attributes; variations per type; evaluation (`services/evaluation.d`: rule order, sticky buckets, attribute comparison, reasons); roles; EN/DE catalog |
| `ports/*` | D interfaces | Driving use case and service ports (statistics, notifications, search); driven repository ports; the gateway `IEvaluationCounter` |
| `application/*` | D classes | Interactors (instances, flags, rules, evaluation, access, housekeeping) with authorization, cross-entity rules (cascades, variations in use, archived flags) and auditing; statistics, notifications, search, capabilities, demo data |
| `persistence/*` | D classes | Generic document repository, compile-time entity mapping, file store, SQLite store, MongoDB store |
| `infrastructure/*` | D classes | Configuration layering, JWT issuing, PBKDF2 hashing, the in-memory evaluation counter, language middleware, audit trail, housekeeping worker, composition root |
| `presentation/*` | D classes | EDM model, OData engine, row builders, REST (with the evaluation API), auth, health, static Fiori app, CLI, GtkD GUI |
| `frontend/` | OpenUI5 app | Shell with central search, notifications, help and user menu (profile, settings, language, password); 6 pages (Overview, Instances, Flags, Flag, Evaluation, Administration); dialogs for instance, flag, rule, copy, user, role, profile, password, settings and help; session, settings and notification models; i18n |
| `approuter/` | Node.js | XSUAA login, CSRF, routing to the service, serving the app on BTP |

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry): `mta.yaml`

* The module `feature-flags-srv` is built with ldc2 and runs on the binary buildpack. It uses
  `FEATURE_FLAGS_STORAGE=mongodb` and has a health check on `/health`.
* The module `feature-flags-approuter` serves the frontend and forwards the token.
* Resources:
  * `feature-flags-xsuaa`, configured by `xs-security.json`: scopes Read, Evaluate, Toggle, Configure and Admin;
    five role templates and role collections; and the authorities Read and Evaluate for applications.
  * `feature-flags-mongodb`, an existing service.
  * `feature-flags-config`, a user-provided service with runtime overrides.

### Kubernetes: `k8s/`

* A ConfigMap holds the `FEATURE_FLAGS_*` settings (port 8134, MongoDB storage, JWT login, flag hygiene). An
  optional Secret (from `secret.example.yaml`) holds the JWT secret, the admin password and the MongoDB URI.
* The Deployment has probes on `/health` and resource limits. A ClusterIP Service exposes port 8134.
* With several replicas, each counts its own evaluations and writes them in its housekeeping; the counts add up.

### Container

* `backend/Dockerfile` builds in two stages: an ldc build, then an Ubuntu runtime with libsqlite3, a non-root user,
  port 8134 and a `/data` volume.

## 9. Standards profile (A8)

| Area | Standard |
|---|---|
| API | OData v4.0 (JSON format, CSDL XML, $batch), REST/JSON, HTTP/1.1 |
| UI | SAP Fiori 3 design (Quartz and Horizon themes, high contrast), OpenUI5 1.120 |
| Security | OAuth 2.0 bearer tokens and client credentials, JWT (RFC 7519), HS256 / RS256, PBKDF2 (RFC 8018), XSUAA scopes |
| Data | ISO 8601 timestamps (UTC), JSON (RFC 8259) for JSON variations, CRC-32 (ISO 3309) for rollout buckets |
| i18n | BCP 47 language tags, `Accept-Language` / `Content-Language`, `.properties` resource bundles |
| Deployment | MTA (SAP), Kubernetes manifests, OCI container images |

## 10. Security and constraints

| Topic | Measure |
|---|---|
| Authentication | XSUAA (RS256) on BTP; otherwise the built-in login (HS256, `jwtSecret` ≥ 32 characters, TTL 1 h). The `open` mode is for development only, and the UI warns about it |
| Authorization | Scopes on entity sets and actions (engine), checked again in every use case. Applications only need Evaluate; state changes need Toggle; maintenance needs Configure |
| Integrity | Instance, name and type of a flag and the flag of a rule are fixed after creation. Archived flags cannot be changed. A variation that a rule serves cannot be removed. Variations are validated per type (numbers, JSON) |
| Evaluation limits | At most `maxEvaluationBatch` named flags per request; attribute names are validated |
| Passwords | PBKDF2-HMAC-SHA256 (random salt), constant-time compare, at least 10 characters and not only digits |
| Brute force | Accounts are locked temporarily after 5 failed logins (15 min); failed logins are reported to administrators |
| Administration safety | The last unlocked administrator cannot be removed, locked or lose Admin; the scopes of the built-in Administrator role are fixed |
| Data protection | Responses never contain password hashes. Identifiers and attributes of evaluations are not stored, only counts |
| Input | Payloads are validated against the EDM. The request limit is 1 MiB |
| Browser | The UI keeps the token in `sessionStorage` (per tab), and settings and the read state of notifications in `localStorage` (no personal data) |
| Secrets | `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored |
| Tenancy | Every record is keyed by tenant; the tenant comes from the token (`zid`) |

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal / clean architecture under `backend/source/uim/platform/feature_flags/` | Business rules can be tested without HTTP or storage, and adapters can be replaced |
| AD2 | Evaluation as a pure domain service (`domain/services/evaluation.d`) | Deterministic and unit-testable. The API, the OData action, the CLI and the quick test share one definition |
| AD3 | Sticky percentage buckets from `crc32(flagName ":" identifier) % 100` | Stable across processes and restarts without storing assignments. Each flag gets its own distribution |
| AD4 | Evaluation counters in memory behind `IEvaluationCounter`, written by the housekeeping and on shutdown | An evaluation does not write to the store; reads include the pending counts |
| AD5 | State changes and copies are actions, not PATCHes | Their scope (Toggle) differs from maintenance (Configure), and auditing always runs |
| AD6 | Archive instead of delete for retired flags | Applications that still ask get the off variation instead of `notFound` |
| AD7 | Notifications computed on request with stable ids; the read state stays in the browser | No notification store and no fan-out; the list always reflects the current data |
| AD8 | Search and notifications as application services behind driving ports | The UI header, the REST API and the CLI share them, and authorization (Admin-only kinds) lives in one place |
| AD9 | One OData engine for OData, REST, CLI and GUI | Validation, authorization and messages are the same everywhere |
| AD10 | A generic document store (memory, file, SQLite, MongoDB) with compile-time entity mapping | One code path for four storages |
| AD11 | Built-in JWT login next to XSUAA | Runs outside BTP with real users and roles; tokens use XSUAA-compatible claims |
| AD12 | uim-framework 26.12.1 (`uim.service`); the audit timestamps of `TenantEntity` are `SysTime`, domain times stay std time (`toSysTime` / `toStdTime`) | The current framework release; storage formats are unchanged |
| AD13 | The entity is `FeatureFlag` (not `Flag`) | `Flag` clashes with `std.typecons.Flag` |
| AD14 | Personal settings (theme, density, start page, polling) in the browser; the language in the profile | Settings may differ per device; the language also drives backend messages and notifications |
