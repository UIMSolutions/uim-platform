# NAF v4 Architecture Description — UIM Redis Service

This is the architecture description of the UIM Redis Service, organized along the grid of the NATO Architecture
Framework v4 (NAF v4). The implementation has three parts: a D/vibe.d backend ([backend/](backend/)), an SAP Fiori 3 /
OpenUI5 frontend ([frontend/](frontend/)) and an approuter ([approuter/](approuter/)). It is deployed with
[mta.yaml](mta.yaml), the manifests in [k8s/](k8s/), or a container image. The diagrams are in [uml.md](uml.md).

| Item | Value |
|---|---|
| Architecture | UIM Redis Service 2.0.0 |
| Purpose | Offer managed Redis caches. The service keeps a catalog of service plans and runs the lifecycle of instances on four hyperscalers. Applications connect through bindings with generated credentials and IP access rules. The service also covers the keys of an instance (TTL, eviction, hit rate), backups and restores, and identity and access management |
| Scope | One service for a set of tenants (data is separated by tenant id). The management plane is real; the data plane is simulated as records |
| Reference | Redis on SAP BTP, Hyperscaler Option (service plans, instances, bindings, allow lists), Redis concepts (data types, TTL, maxmemory policies, RDB/AOF persistence) |

## 1. Grid mapping

| NAF v4 view | Section | Content |
|---|---|---|
| C1 Capability taxonomy | 2 | Capabilities of the service |
| C2 Enterprise vision | 2 | Goals and constraints |
| C4 / L4 Processes | 3 | Offering, provisioning, connecting, operating, monitoring, administering |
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
Redis Service
├─ C1 Catalog
│  └─ C1.1 Service plans               tiers, hyperscalers, memory / connection / binding limits, HA, persistence, backups
├─ C2 Provisioning
│  ├─ C2.1 Instances                   name, hyperscaler and region, version, sizing, eviction policy, TLS, HA, persistence
│  └─ C2.2 Lifecycle                   provisioning, updating, stopping, deleting; asynchronous completion by the worker
├─ C3 Connectivity
│  ├─ C3.1 Bindings                    generated credentials, URI, expiry, rotation, revocation
│  └─ C3.2 Access rules                IPv4 / IPv6 CIDR allow and deny rules with priorities; access check
├─ C4 Data
│  ├─ C4.1 Keys                        six data types, value checks, TTL, memory accounting, eviction, hit rate
│  └─ C4.2 Backups                     manual and scheduled snapshots, retention, restore
├─ C5 Identity and access management   built-in login (JWT), users, roles, scopes, XSUAA integration, lockout
├─ C6 Auditing and monitoring          audit log, KPIs, health, housekeeping metrics
└─ C7 Internationalization             English and German UI and messages
```

### C2 — Enterprise vision

| Goal | Measure |
|---|---|
| Self-service within limits | Instances are checked against their plan (hyperscaler, memory, connections, HA, persistence, retention); deprecated plans take no new instances; free plans are small by rule |
| Safe connectivity | Passwords are generated, never listed and never logged; bindings expire, rotate and revoke; access rules restrict clients by IP range, and the access check explains every decision |
| Predictable caches | Memory is accounted per key; writes beyond the memory evict by the instance's policy or fail under `noeviction`; TTLs expire lazily and in the housekeeping |
| Recoverability | Scheduled and manual backups with retention; a restore replaces the keys with the snapshot |
| Visibility | KPIs (instances by status, provisioned memory, hit rate, expiring bindings, backups) and memory usage per instance on the overview |
| Traceability | Every change, status change, credential view, rotation, eviction and restore is in the audit log |
| Least privilege | Five scopes: Read, Operate (developers), Provision (platform operators), Configure (catalog), Admin |

Constraints: the service runs on SAP BTP, on Kubernetes or standalone. It does not start or proxy Redis servers. The
host names it derives are placeholders, and billing and metering are out of scope.

## 3. Processes (C4 / L4)

| Process | Actors | Steps |
|---|---|---|
| P1 Offer plans | Redis manager (Configure) | Create plans with tier, hyperscalers and limits; deprecate old plans |
| P2 Provision an instance | Platform operator (Provision) | Create an instance of a plan in a region; the worker completes provisioning; add access rules; resize or reconfigure (update) |
| P3 Connect an application | Developer (Operate) | Create a binding, show its credentials and hand them to the application; rotate them regularly; revoke when the application is retired |
| P4 Work with data | Developer (Operate) | Set and read keys with TTL; flush an instance; request a backup, restore it |
| P5 Operate | Developer / operator (Operate) | Stop and start instances; check whether a client address is allowed |
| P6 Monitor | Viewer (Read) | KPIs, memory usage and hit rate per instance, expiring bindings, failed backups |
| P7 Administer | Administrator (Admin) | Users, roles and scopes; unlock accounts; review and purge the audit log |
| P8 Housekeeping | Worker (system) | Finish pending operations, take requested and scheduled backups, expire keys and backups, remove deleted instances after the retention, purge old audit log entries |

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Consumers | Functions |
|---|---|---|---|
| S1 OData v4 | `/odata/v4/redis` ($metadata with UI annotations, $batch) | Fiori app, integration tools | CRUD of 9 entity sets, the Statistics singleton, 14 unbound actions (`SetInstanceStatus`, `ShowBindingCredentials`, `CheckAccess`, `LookupKey`, `RestoreBackup`, …) |
| S2 REST | `/api/v1/redis` | Applications, scripts, CI/CD | The same operations as resources; `/status`, `/flush`, `/credentials`, `/rotate`, `/revoke`, `/restore`, `/check-access` sub-resources, `GET /instances/{id}/keys/{key}`, children |
| S3 Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout` | Fiori app, clients | Built-in login, profile, password |
| S4 Health | `/health`, `/api/v1/health` | CF / Kubernetes probes | Liveness, configuration summary, housekeeping metrics |
| S5 CLI / GUI | `uim-redis-cli`, GtkD browser | Administrators, scripts | All operations against the same storage |

All channels use one engine (the OData engine over the driving ports), so they behave the same way.

## 5. Logical / operational viewpoint (L2 / L3)

```
 [Browser: Fiori app]   ──HTTPS──▶ [Approuter (XSUAA)] ──HTTPS + JWT──▶ [Redis service]
 [Application / CI]     ──HTTPS + JWT (scope Operate)───────────────────▶ [Redis service]
 [Redis service]        ──▶ [Document store: memory | JSON file | SQLite | MongoDB]
 [Redis service]        ──▶ [Structured log (stdout)]
 [Application]          ··· redis(s)://user:password@host:port (credentials from a binding; outside this service)
```

| Exchange | From → To | Content | Protocol |
|---|---|---|---|
| IE1 | UI → service | Entity reads and writes, actions | OData v4 JSON over HTTPS, `Accept-Language` |
| IE2 | UI → auth | Credentials → access token | JSON over HTTPS |
| IE3 | Application / CI → service | Bindings and their credentials, keys, backups | JSON over HTTPS |
| IE4 | Approuter → service | Requests forwarded with the XSUAA token | HTTPS, `Authorization: Bearer` |
| IE5 | Service → store | Records (flat JSON documents per collection `rds.*` and tenant) | In-process, file I/O, SQLite, MongoDB wire protocol |
| IE6 | Service → log | Audit events and service events | JSON lines |

## 6. Logical data model (L7)

| Entity | Key | Main attributes | Relations |
|---|---|---|---|
| ServicePlan | id | name, code (unique), tier, status, hyperscalers, memoryMb, maxConnections, maxBindings, haSupported, persistenceSupported, backupRetentionDays | instances |
| ServiceInstance | id | name (unique DNS label), status, statusMessage, hyperscaler, region (fixed), redisVersion, memoryMb, maxConnections, haEnabled, tlsEnabled, persistenceMode, maxMemoryPolicy, timeoutSeconds, notifyKeyspaceEvents, backup schedule, provisionedAt, lastBackupAt, hits, misses, evictedKeys, expiredKeys | plan; bindings, access rules, keys, backups |
| ServiceBinding | id | name (= username, fixed), appName, status, password (never listed), expiresAt, rotatedAt, revokedAt | instance (fixed) |
| AccessRule | id | cidr (canonical), action (allow / deny), priority, status | instance (fixed) |
| CacheEntry | id | key (fixed, unique per instance), entryType, value, ttlSeconds, expiresAt, sizeBytes, hits, lastAccessedAt | instance (fixed) |
| Backup | id | kind, status, message, snapshot (never listed), keyCount, sizeKb, completedAt, expiresAt, restoredAt | instance (fixed) |
| UserAccount | id (user name) | displayName, email, language, passwordHash, roles, lock state | roles |
| Role | id | name, scopes, builtIn | assigned to users |
| LogEntry | id | category, severity, eventType, subject, message, details | actor = createdBy |

Every entity also carries `tenantId`, `createdAt`, `createdBy`, `updatedAt` and `updatedBy`.

## 7. Resource viewpoint (P1 / P2)

| Component | Type | Responsibility |
|---|---|---|
| `domain/*` | D modules | Entities and their rules, status networks, eviction selection, access decision, IP networks (IPv4 / IPv6 CIDR), value rules (codes, DNS labels, regions, keys), roles, EN/DE catalog |
| `ports/*` | D interfaces | Driving use case ports, driven repository, gateway (secret generator), messaging and unit of work ports |
| `application/*` | D classes | Interactors (catalog, instances, connectivity, data, access, housekeeping) with authorization, cross-entity rules and auditing; statistics, capabilities, demo data |
| `persistence/*` | D classes | Generic document repository, compile-time entity mapping, batching file store, SQLite store, MongoDB store |
| `infrastructure/*` | D classes | Configuration layering, JWT issuing, PBKDF2 hashing, random secret generator, language middleware, audit trail, housekeeping worker, composition root |
| `presentation/*` | D classes | EDM model, OData engine and row builders, REST, auth, health, static Fiori app, CLI, GtkD GUI |
| `frontend/` | OpenUI5 app | Shell (side navigation, EN/DE switch, user menu), 5 pages (Overview, Instances, Connectivity, Data, Administration), 8 maintenance dialogs, status, access check and credentials dialogs, session model, i18n |
| `approuter/` | Node.js | XSUAA login, CSRF, routing to the service, serving the app on BTP |

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry): `mta.yaml`

* The module `redis-srv` is built with ldc2 and runs on the binary buildpack. It uses `REDIS_STORAGE=mongodb` and has
  a health check on `/health`.
* The module `redis-approuter` serves the frontend and forwards the token.
* Resources:
  * `redis-xsuaa`, configured by `xs-security.json`: scopes Read, Operate, Provision, Configure and Admin, with five
    role templates and role collections.
  * `redis-mongodb`, an existing service.
  * `redis-config`, a user-provided service with runtime overrides.

### Kubernetes: `k8s/`

* A ConfigMap holds the `REDIS_*` settings (port 8130, MongoDB storage, JWT login). An optional Secret (from
  `secret.example.yaml`) holds the JWT secret, the admin password and the MongoDB URI.
* The Deployment has probes on `/health` and resource limits; with MongoDB it can scale out. A ClusterIP Service
  exposes port 8130.

### Container

* `backend/Dockerfile` builds in two stages: an ldc build, then an Ubuntu runtime with libsqlite3, a non-root user,
  port 8130 and a `/data` volume.

## 9. Standards profile (A8)

| Area | Standard |
|---|---|
| API | OData v4.0 (JSON format, CSDL XML, $batch), REST/JSON, HTTP/1.1 |
| UI | SAP Fiori 3 design (sap_fiori_3 theme), OpenUI5 1.120 |
| Security | OAuth 2.0 bearer tokens, JWT (RFC 7519), HS256 / RS256, PBKDF2 (RFC 8018), XSUAA scopes |
| Network | IPv4 (RFC 791), IPv6 (RFC 4291) with the text form of RFC 5952, CIDR (RFC 4632), DNS labels (RFC 1123), `redis://` / `rediss://` URIs |
| Data | ISO 8601 dates and timestamps (UTC), JSON (RFC 8259) for cache values |
| i18n | BCP 47 language tags, `Accept-Language` / `Content-Language`, `.properties` resource bundles |
| Deployment | MTA (SAP), Kubernetes manifests, OCI container images |

## 10. Security and constraints

| Topic | Measure |
|---|---|
| Authentication | XSUAA (RS256) on BTP; otherwise the built-in login (HS256, `jwtSecret` ≥ 32 characters, TTL 1 h). The `open` mode is for development only, and the UI warns about it |
| Authorization | Scopes on entity sets and actions (engine) and again in every use case. Keys need Operate even to be read, deleting an instance needs Provision, and plans need Configure |
| Binding credentials | 256-bit random passwords from the system CSPRNG; returned only by the credentials and rotate actions, never in rows, lists or logs; rotation invalidates the old password at once; revoked and expired bindings return no credentials |
| Network access | IPv4 / IPv6 CIDR rules with priorities; with allow rules, everything else is denied; host bits must be zero |
| Passwords | PBKDF2-HMAC-SHA256 (120 000 iterations, random salt), constant-time compare, policy of at least 10 characters and not only digits |
| Brute force | Accounts are locked temporarily after 5 failed logins (15 min); unknown users and wrong passwords get the same answer |
| Administration safety | The last unlocked administrator cannot be removed, locked or lose Admin; the scopes of the built-in Administrator role are fixed |
| Data protection | Responses never contain password hashes, binding passwords or backup snapshots. The audit log carries ids and field names, never values or secrets. Deleted instances and their data are removed after `deletedRetentionDays` |
| Input | Payloads are validated against the EDM: unknown properties are refused, immutable ones are ignored. Value rules cover ids, codes, DNS labels, regions, keys (≤ 512 bytes), CIDRs, e-mail addresses and the JSON shape of each data type. The request limit is 1 MiB |
| Secrets | `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored |
| Tenancy | Every record is keyed by tenant; the tenant comes from the token (`zid`) |

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal / clean architecture under `backend/source/uim/platform/redis/` | Business rules can be tested without HTTP or storage, and adapters can be replaced |
| AD2 | Status networks as pure domain functions (`domain/services/transitions.d`) | One definition for the use cases, the CLI and the tests; the UI mirrors it to offer only valid next statuses |
| AD3 | Status changes are actions, not PATCHes; operations complete asynchronously in the housekeeping | Mirrors a real broker (provisioning takes time); side effects and their scopes always run |
| AD4 | The data plane (keys, TTL, eviction, hits) is simulated as records | The management plane can be developed, tested and demonstrated on every storage without running Redis; the rules (memory accounting, policies) live in pure domain services |
| AD5 | Eviction (`domain/services/eviction.d`) and access decisions (`domain/services/access.d`) as pure functions | Deterministic and unit-testable; the use cases only apply their results |
| AD6 | Binding passwords from an `ISecretGenerator` gateway | Use cases stay deterministic in tests; production uses the CSPRNG |
| AD7 | Backups keep their snapshot inside the backup record, never in a row | Restores are self-contained in every storage; the OData row builder leaves the snapshot out |
| AD8 | One OData engine for OData, REST, CLI and GUI | Validation, authorization and messages are the same everywhere |
| AD9 | A generic document store (memory, file, SQLite, MongoDB) with compile-time entity mapping | One code path for four storages; a new attribute is persisted without mapping code |
| AD10 | Built-in JWT login next to XSUAA | Runs outside BTP with real users and roles; tokens use XSUAA-compatible claims |
| AD11 | Ids `PlanId`, `InstanceId`, `BindingId` (not `ServiceInstanceId`, `ServiceBindingId`) | `uim.service` already exports the latter; the short names avoid ambiguous symbols |
| AD12 | uim-framework 26.11.3 (`uim.service`), not 26.12.1 | 26.12.1 changes the audit timestamps of `TenantEntity` to `SysTime` and breaks the shared service template; upgrade together with the other platform services |
