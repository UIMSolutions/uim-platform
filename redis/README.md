# UIM Redis Service

A service for **managed Redis caches** in the style of *Redis on SAP BTP, Hyperscaler Option*. You keep a catalog of
**service plans**, provision **instances** of a plan on a hyperscaler (AWS, Azure, Google Cloud, Alibaba Cloud),
**bind** applications to them with generated credentials, restrict network access with **IP access rules**, work
with the **keys** of an instance (TTL, memory accounting, eviction by the instance's policy, hit rate) and take and
restore **backups**. The service has a built-in login (JWT) with users and roles, an audit log, and a UI in English
and German.

The service simulates the management plane of Redis. It does not start real Redis servers. Instances, their memory
and their keys are records, so the data plane (keys, TTL, eviction, hits and misses) can be used and tested in every
storage, from memory up to MongoDB.

| Part | Technology | Path |
|---|---|---|
| Backend | D, vibe.d 0.10.7, uim-framework 26.11.3 (`uim.service`), hexagonal / clean architecture | [backend/](backend/) |
| Frontend | SAP Fiori 3 / OpenUI5 1.120 (English, German) | [frontend/](frontend/) |
| Approuter | `@sap/approuter` with XSUAA | [approuter/](approuter/) |
| Deployment | MTA (SAP BTP Cloud Foundry), Kubernetes, container image | [mta.yaml](mta.yaml), [k8s/](k8s/), [backend/Dockerfile](backend/Dockerfile) |

More documentation: [uml.md](uml.md) has the class, component, state and sequence diagrams, and
[nafv4.md](nafv4.md) is the NAF v4 architecture description.

---

## Concepts

| Resource | Purpose |
|---|---|
| **Service plan** | An offering of the catalog with a unique **code** (`STD-1G`). It has a **tier** (`free`, `basic`, `standard`, `premium`), the **hyperscalers** it is offered on, and limits: memory, connections and bindings per instance, high availability, persistence, and backup retention. Status `available` or `deprecated`. |
| **Service instance** | A Redis cache of a plan: a DNS name, a hyperscaler and region (both fixed), a Redis version (`6.2`, `7.0`, `7.2`), memory and connection limits (0 means the plan's), TLS, HA, persistence (`none`, `rdb`, `aof`, `rdb-aof`), an **eviction policy** (`noeviction`, `allkeys-lru`, `volatile-lru`, …, `volatile-ttl`), an idle timeout, keyspace notifications and a backup schedule. Its **host** is derived (`<name>.<region>.redis.<hyperscaler>.example`, port 6379 or 6380 with TLS). It counts hits, misses, evicted and expired keys. |
| **Service binding** | Access of an application to an instance. Its name is the Redis **username**; the **password is generated** and shown only on request (`ShowBindingCredentials`), together with host, port and the `redis(s)://` URI. A binding can expire, can be **rotated** (new password at once) and **revoked**. |
| **Access rule** | An IPv4 or IPv6 **CIDR** range (`10.0.0.0/8`, `2001:db8::/32`) that is **allowed** or **denied**, with a priority. `CheckAccess` answers whether a client address would reach an instance. |
| **Cache entry (key)** | A key of an instance with a type (`string`, `hash`, `list`, `set`, `zset`, `stream`), a value, an optional **TTL**, its size, hits and last access. |
| **Backup** | A snapshot of the keys of an instance, `manual` or `scheduled`, with an expiry from the retention. It can be **restored** into the instance. |

### Status networks

| Resource | Network |
|---|---|
| Plan | `available ⇄ deprecated` |
| Instance | `provisioning → active \| failed`; `active → updating \| stopped \| deleting`; `updating → active \| failed`; `stopped → active \| deleting`; `failed → provisioning \| deleting`; `deleting → deleted` |
| Backup | `requested → running \| failed`; `running → completed \| failed` |
| Binding | `active → revoked` (by `RevokeBinding`) |

### Business rules (enforced by the use cases, not by the adapters)

* **Catalog**: plan codes are unique. Free plans offer at most 1 GB and no HA. A deprecated plan takes no new
  instances, and a plan with instances cannot be deleted.
* **Provisioning**: an instance stays within its plan: the hyperscaler is offered, and memory, connections, HA,
  persistence and backup retention do not exceed the plan. Names are unique DNS labels, and versions only move
  forward. A new instance starts `provisioning`. A change to sizing, version, policy or features of an active
  instance moves it to `updating`. The **housekeeping** finishes pending operations (`provisioning`/`updating` →
  `active`, `deleting` → `deleted`) and removes deleted instances, with their keys, bindings, rules and backups, after
  `deletedRetentionDays`.
* **Status changes** need Operate; `deleting` and `deleted` need Provision. A status change replaces the status note.
* **Bindings** need a running instance and stay within the plan's `maxBindings`. Revoked or expired bindings are
  not usable; their credentials cannot be shown or rotated.
* **Access rules** are checked by priority (lower first). The first matching active rule decides. Without any
  rule an instance is open; with allow rules, an address that matches none of them is denied. CIDR host bits must be
  zero (`10.0.0.1/8` is refused), and ranges are stored in canonical form.
* **Keys** are visible only with Operate. Writes need a running instance. Values are checked against their type:
  hashes are JSON objects; lists, sets and streams are arrays; sets have no duplicates; sorted sets have numeric
  scores. Expired keys are gone at once (lazy expiry) and are removed by the housekeeping. A write that exceeds the
  instance memory **evicts** other keys by the instance's policy (LRU, LFU, random, shortest TTL; `volatile-*` only
  among keys with a TTL). Under `noeviction`, the write fails. A read (`LookupKey`) counts a hit or a miss.
* **Backups**: a requested backup is taken by the next housekeeping run, or along `SetBackupStatus`. Instances with
  a backup schedule get scheduled backups. Restoring replaces the keys of the instance with the snapshot, and the
  housekeeping removes expired backups.
* **Flush** removes every key of a running instance.

---

## Identity and access management

The service has three authentication modes. The mode is selected automatically:

| Mode | When | Login | Tokens |
|---|---|---|---|
| `xsuaa` | An XSUAA binding is present in `VCAP_SERVICES` (SAP BTP) | The approuter | RS256 tokens of XSUAA, scopes `$XSAPPNAME.<Scope>` |
| `jwt` | `authMode: "jwt"` (the default in `config/default.json`) | Built-in: `POST /auth/login` | HS256 tokens signed with `jwtSecret`, XSUAA-compatible claims (`scope`, `zid`, `user_name`, `roles`, `locale`) |
| `open` | `authMode: "open"` | None (local development only) | – (every request has all scopes) |

### Scopes and roles

| Scope | Grants |
|---|---|
| `Read` | Read plans, instances, bindings, access rules, backups, the KPIs; `CheckAccess` |
| `Operate` | Keys (read, write, delete), flush, instance status (start, stop), bindings and their credentials (create, rotate, revoke), request, set the status of and restore backups |
| `Provision` | Create, change and delete instances (incl. the `deleting` status) and access rules. Includes `Operate` |
| `Configure` | Service plans and their status; housekeeping and demo content. Includes `Provision` |
| `Admin` | Users, roles, the audit log |

Every scope includes Read; Configure includes Provision, and Provision includes Operate.

| Built-in role (= XSUAA role template) | Scopes |
|---|---|
| `Viewer` (default for new users) | Read |
| `Developer` | Read, Operate |
| `PlatformOperator` | Read, Operate, Provision |
| `RedisManager` | Read, Operate, Provision, Configure |
| `Administrator` | all (cannot be changed) |

You can add your own roles in *Administration → Roles*. Built-in roles cannot be deleted. There is always at least one
unlocked administrator.

### Login flow (`jwt` mode)

1. On the first start, `admin` is created. Its password comes from `adminPassword`; if that is empty, a generated
   password is logged **once**.
2. `POST /auth/login {username, password, tenant?}` returns `{access_token, token_type, expires_in, scope, user}`.
3. Every REST and OData call then sends `Authorization: Bearer <token>`. Without a token the answer is `401`; without
   the needed scope it is `403`.
4. Passwords are stored as PBKDF2-HMAC-SHA256 hashes (120 000 iterations, salted, compared in constant time). After
   `maxFailedLogins` failed attempts the account is locked for `lockSeconds`.
5. `GET /auth/me`, `PATCH /auth/me` (own profile), `POST /auth/password` (own password), `POST /auth/logout`.

In the Fiori app the login dialog appears before any data is loaded. Buttons are shown only when you have the scope
for them.

### Audit log

Every change is written to the structured log and to the persistent audit log: logins, users and roles, every create,
update and delete, status changes, credential views and rotations, revocations, flushes, evictions, restores, purges
and housekeeping. Each entry has a category (`security`, `administration`, `catalog`, `provisioning`, `connectivity`,
`data`, `system`) and a severity. Passwords are never logged.

---

## Internationalization (English, German)

* **UI**: [frontend/i18n/i18n.properties](frontend/i18n/i18n.properties) (English) and
  [i18n_de.properties](frontend/i18n/i18n_de.properties) (German) have the same keys, and every enum value is
  translated (`enum_*`). The language comes from the user's profile, the EN/DE switch in the shell bar, or the browser.
* **Backend messages**:
  [domain/exceptions/messages.d](backend/source/uim/platform/redis/domain/exceptions/messages.d) holds every business
  message in English and German; a unit test checks that both catalogs have the same keys. Each request is answered
  in the language of its `Accept-Language` header or `sap-language` parameter. The CLI takes `--lang=de` or follows
  `LANG`.

---

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | In the process | Tests and throw-away demos |
| `file` | One JSON snapshot (`dataFile`), written once per batch | Development; shared by server, CLI and GUI |
| `sqlite` / `database` | One SQLite file (`databaseFile`), WAL, one transaction per batch | Single node, larger data |
| `mongodb` | A MongoDB database (`mongoUri`, `mongoDatabase`), collections `rds.*` | Several instances, Kubernetes, SAP BTP |

A bound MongoDB service in `VCAP_SERVICES` takes precedence over `mongoUri`.

---

## Project layout

```
redis/
├─ mta.yaml                     SAP BTP deployment (backend, approuter, XSUAA, MongoDB, config service)
├─ backend/
│  ├─ dub.sdl                   configurations defaultRun (server), cli, gui, defaultTest
│  ├─ config/default.json       defaults (overridden by REDIS_* env and VCAP_SERVICES)
│  ├─ source/app.d · cli.d · gui.d
│  ├─ source/uim/platform/redis/
│  │  ├─ domain/                entities, types (ids, names, scopes, IP networks), enumerations,
│  │  │                         exceptions + EN/DE catalog, services (status networks, eviction, access, roles)
│  │  ├─ ports/                 use cases, repositories, storages (unit of work), gateways, messaging, services
│  │  ├─ application/           DTOs, use cases (catalog, instances, connectivity, data, access, housekeeping),
│  │  │                         services (statistics, capabilities, demo data, support)
│  │  ├─ persistence/           repositories, storages (memory, file, SQLite, MongoDB), mappers, records
│  │  ├─ infrastructure/        configuration, security (JWT, PBKDF2, secret generator), i18n, logging,
│  │  │                         monitoring, workers, container
│  │  └─ presentation/          odata (EDM model, engine), http (REST, auth, health), web (/app), cli, gui
│  └─ tests/redis_flows.d       end-to-end flows on every storage
├─ frontend/                    Fiori 3 app: view/, controller/, fragment/, model/, i18n/, localService/, test/
├─ approuter/                   xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
└─ k8s/                         configmap, deployment, service, secret.example
```

The Fiori app has five pages:

* *Overview*: KPIs, instances by memory usage, demo content and housekeeping.
* *Instances*: instances with memory, hit rate, details and flush, plus the service plans.
* *Connectivity*: bindings with credentials, rotate and revoke, plus the access rules with an access check.
* *Data*: keys with get, set and TTL, plus backups with restore.
* *Administration*: users, roles and the audit log.

The *Set Status* dialog offers only the next statuses of the status network.

> The folders `source/`, `tests/`, `views/`, `docs/` and the files `dub.sdl`, `dub.selections.json`, `Dockerfile` and
> `Containerfile` at the root of `redis/` are the previous, single-module version of the service. They are no longer
> built and can be removed.

---

## Build and run

You need dmd 2.11x or ldc2 1.40+, dub, and libsqlite3 (`libsqlite3-dev`).

### Local development

```bash
cd redis/backend
dub build                                   # → build/uim-redis-platform-service
./build/uim-redis-platform-service
# config/default.json: port 8130, storage file (data/redis.json), authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8130/app/index.html   (sign in as admin; "Create demo content")
# OData:     http://localhost:8130/odata/v4/redis/$metadata
# REST:      http://localhost:8130/api/v1/redis/capabilities
# Health:    http://localhost:8130/health

# without login (development only), in SQLite
REDIS_AUTH_MODE=open REDIS_STORAGE=sqlite ./build/uim-redis-platform-service

# MongoDB
REDIS_STORAGE=mongodb REDIS_MONGO_URI=mongodb://localhost:27017 ./build/uim-redis-platform-service
```

The demo content:

* **Plans**: four, `trial`, `standard-1g`, `premium-8g` and a deprecated `basic-256m`.
* **Instances**: four.
  * `session-store`: premium, AWS, HA, RDB+AOF, nightly backups.
  * `product-cache`: Azure, 80 % hit rate.
  * `analytics`: stopped.
  * `edge-cache`: still provisioning.
* **Bindings**: four, one of them revoked and one expiring.
* **Access rules**: four, including a denied lab network and an IPv6 office range.
* **Keys**: nine of every type, some with a TTL.
* **Backups**: one completed backup.

### CLI

```bash
dub build --config=cli
./build/uim-redis-cli help
./build/uim-redis-cli seed
./build/uim-redis-cli instances --status=active
./build/uim-redis-cli check-access session-store 10.66.3.4        # denied (by rule 'lab-network')
./build/uim-redis-cli get-key product-cache product:MAT-100       # counts a hit
./build/uim-redis-cli set-key product-cache promo:xmas '"20 %"' --ttl=3600
./build/uim-redis-cli credentials shop-web
./build/uim-redis-cli rotate shop-web
./build/uim-redis-cli backup session-store --description="Before the release"
./build/uim-redis-cli housekeeping                                # finishes operations, takes the backup
./build/uim-redis-cli flush analytics --lang=de                   # rejected: stopped (German message)
./build/uim-redis-cli list CacheEntries --filter="entryType eq 'hash'"   # generic entity commands
```

The CLI and the GUI (`dub build --config=gui`, GtkD 3) use the same container and storage as the server. With the
`file` and `sqlite` storages they share data with a running server.

### Container / Kubernetes / SAP BTP

```bash
# from redis/
docker build -f backend/Dockerfile -t uim-platform/redis .
docker run -p 8130:8130 -e REDIS_JWT_SECRET=$(openssl rand -base64 48) \
  -e REDIS_ADMIN_PASSWORD='change me now' -v redis-data:/data uim-platform/redis

cp k8s/secret.example.yaml k8s/secret.yaml   # fill in, never commit
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-redis_2.0.0.mtar
```

On SAP BTP the XSUAA binding switches the service to `xsuaa` mode. Assign the role collections `RedisViewer`,
`RedisDeveloper`, `RedisPlatformOperator`, `RedisManager` and `RedisAdministrator`.

---

## APIs

### OData v4 — `/odata/v4/redis`

Entity sets: `ServicePlans`, `ServiceInstances`, `ServiceBindings`, `AccessRules`, `Backups`, `CacheEntries`
(Operate), `Users`, `Roles`, `LogEntries` (read only) and `Statistics` (singleton). Query options: `$filter` (incl.
`in`, `contains`, …), `$orderby`, `$top`, `$skip`, `$count`, `$search` and `$select`; `$batch` is supported.
`$metadata` includes Fiori UI annotations. Names of referenced objects, counts, memory usage, hit rate, host,
remaining TTL and the usability of bindings are computed. Passwords and backup snapshots are never part of a row.

Unbound actions:

* Catalog and instances: `SetPlanStatus`, `SetInstanceStatus` (with `message`), `FlushInstance`.
* Bindings: `ShowBindingCredentials`, `RotateBindingCredentials`, `RevokeBinding`.
* Access: `CheckAccess` (`instanceId`, `address`).
* Backups and keys: `SetBackupStatus` (with `message`), `RestoreBackup`, `LookupKey` (`instanceId`, `key`).
* Operations: `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`.

A cache value is always sent as a JSON **string** (`"value": "{\"a\":1}"`).

### REST — `/api/v1/redis`

| Method | Path | |
|---|---|---|
| GET | `/<resource>[?$filter=…&$orderby=…&$top=…]` | `{count, resources}` |
| GET / POST / PUT / PATCH / DELETE | `/<resource>[/{id}]` | Resources: `plans`, `instances`, `bindings`, `accessrules`, `backups`, `entries`, `users`, `roles`, `logs` (read) |
| POST | `/plans/{id}/status {status}` · `/instances/{id}/status {status, message?}` · `/backups/{id}/status {status, message?}` | Status changes |
| POST | `/instances/{id}/flush` · `/instances/{id}/check-access {address}` | |
| GET | `/instances/{id}/keys/{key}` | Read a key (counts a hit or a miss) |
| POST | `/bindings/{id}/credentials` · `/bindings/{id}/rotate` · `/bindings/{id}/revoke` | |
| POST | `/backups/{id}/restore` · `/users/{id}/unlock` | |
| GET | `/plans/{id}/instances`, `/instances/{id}/bindings` · `accessrules` · `backups` · `entries` | Children |
| POST | `/housekeeping` · `/logs/purge` · `/demo-data` | |
| GET | `/statistics` · `/capabilities` · `/meta` | |

Errors have the form `{"error": {code, message, requestId, target}}` with the status 400, 401, 403, 404, 409, 413,
422 or 500. The message is in the caller's language.

### Auth and health

`GET /auth/config` (public), `POST /auth/login`, `GET|PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`, and
`GET /health` (also `/api/v1/health`, with the housekeeping metrics).

---

## Configuration

Values are applied in this order, each overriding the one before: built-in defaults, then `config/default.json`, then
`config/<UIM_PROFILE>.json`, then `REDIS_<KEY>` environment variables, then `VCAP_SERVICES` (the user-provided
service `redis-config`, and the `mongodb` and `xsuaa` bindings), then CLI options.

| Key (env) | Default | |
|---|---|---|
| `port` (`REDIS_PORT`) | 8130 | |
| `storage` | `file` | `memory` \| `file` \| `sqlite` (`database`) \| `mongodb` |
| `dataFile` / `databaseFile` | `data/redis.json` / `.db` | |
| `mongoUri` / `mongoDatabase` | `mongodb://127.0.0.1:27017` / `uim_redis` | |
| `authMode` | `jwt` | `open` \| `jwt` (XSUAA is detected) |
| `jwtSecret` (`REDIS_JWT_SECRET`) | – | ≥ 32 characters; if empty, a random secret is used and tokens end with the process |
| `tokenTtlSeconds` | 3600 | |
| `adminUser` / `adminPassword` | `admin` / – | The first administrator |
| `passwordIterations`, `maxFailedLogins`, `lockSeconds`, `minPasswordLength` | 120000, 5, 900, 10 | |
| `maxRequestBytes` | 1 MiB | |
| `logRetentionDays` | 30 | Audit log |
| `deletedRetentionDays` | 30 | Deleted instances are removed after; 0 keeps them |
| `housekeepingIntervalSeconds` | 300 | 0 = only on demand |
| `workerTenants` | `["default"]` | |
| `defaultLanguage` | `en` | `en` \| `de` |
| `frontendDir` | `../frontend` | `""` on BTP (the approuter serves the app) |

`uim-redis-cli config` shows the effective configuration with secrets masked.

---

## Tests

```bash
cd redis/backend
dub test        # unit tests of every module + tests/redis_flows.d (memory, file, SQLite)
REDIS_TEST_MONGO_URI=mongodb://localhost:27017 dub test     # also MongoDB
# frontend (served by the backend):
#   http://localhost:8130/app/test/unit/unitTests.qunit.html
#   http://localhost:8130/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

## License

Apache 2.0 — © 2018-2026 Ozan Nurettin Süel (UI-Manufaktur UG *R.I.P*)
