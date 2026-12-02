# UIM Databricks Platform Service

A lakehouse platform service in the style of **SAP Databricks** (SAP Business Data Cloud): **workspaces** with
**clusters** and **SQL warehouses**, **notebooks**, **jobs** and their **runs**, Unity Catalog **tables**, SAP BDC
**data products**, MLflow **experiments** and registered **models**. It includes a built-in login (JWT) with users and
roles, an audit log, and a UI in English and German.

| Part | Technology | Path |
|---|---|---|
| Backend | D, vibe.d 0.10, uim-framework 26.11.3 (`uim.service`), hexagonal / clean architecture | [backend/](backend/) |
| Frontend | SAP Fiori 3 / OpenUI5 1.120 (English, German) | [frontend/](frontend/) |
| Approuter | `@sap/approuter` with XSUAA | [approuter/](approuter/) |
| Deployment | MTA (SAP BTP Cloud Foundry), Kubernetes, container image | [mta.yaml](mta.yaml), [k8s/](k8s/), [backend/Dockerfile](backend/Dockerfile) |

More documentation: [uml.md](uml.md) has the class, component, state and sequence diagrams, and
[nafv4.md](nafv4.md) is the NAF v4 architecture description.

---

## Concepts

| Resource | Purpose |
|---|---|
| **Workspace** | A deployment in a cloud region (`aws`, `azure`, `gcp`) with a storage root and a tier. Status: `provisioning`, `running`, `stopped`, `failed`. Clusters and SQL warehouses start, and jobs run, only in a **running** workspace. Stopping a workspace terminates its clusters, stops its SQL warehouses and cancels its active runs. |
| **Cluster** | Spark compute (`interactive` = all-purpose, `job`, `pipeline`). It has a fixed size or autoscaling (min ≤ max), optional Photon and an **auto termination** after inactivity (0 or 10–43200 minutes). |
| **SQL warehouse** | `classic`, `pro` or `serverless`, with a T-shirt size (`2X-Small` … `4X-Large`), 1–30 clusters and an **auto stop** (serverless: at least 5 minutes and never off). The JDBC URL is derived from the workspace URL. |
| **Notebook** | Python, Scala, R or SQL source at a workspace path (`/Repos/etl/ingest`). The path is unique within the workspace, and every change of the source increments the **revision**. |
| **Job** | One task: `notebook` (an existing notebook path), `spark-jar`, `spark-python`, `pipeline` or `sql` (on a SQL warehouse). It can have a cron schedule (Quartz, 5–7 fields), retries, a timeout, a limit of concurrent runs and default JSON parameters. A job is `active` or `paused`. |
| **Job run** | One execution of a job, with a run number, trigger (`manual`, `periodic`, `retry`), attempt, parameters, state and duration. |
| **Table** | Unity Catalog table `catalog.schema.table`: `managed`, `external` (needs a storage location) or `view` (needs a SQL definition), in the formats Delta, Parquet, CSV, JSON, ORC, Avro or text. |
| **Data product** | An SAP BDC data product shared into the workspace (zero-copy) and mounted into `targetCatalog.targetSchema`. A **sync** makes it `available`. |
| **Experiment** | An MLflow experiment named by a workspace path (`/Users/ada/churn`). |
| **Model** | A registered model with its latest version, the **stage** of that version and its source artifact. |

### Job run life cycle

```
queued ──▶ running ──▶ succeeded | failed | timedOut
queued | running ──cancel──▶ cancelled           queued ──▶ skipped
failed | timedOut ──repair──▶ new run (attempt + 1, trigger retry)
```

* A run starts at once when the job has a free slot (`maxConcurrentRuns`). Otherwise it waits as `queued`, and the
  oldest queued run starts when a running run of the same job finishes.
* Running a job starts its terminated cluster, or its stopped SQL warehouse, automatically. A cluster in state `error`
  cannot run jobs.
* A run can be repaired while its attempt ≤ the job's `maxRetries`.
* The housekeeping times out runs that run longer than the job's `timeoutSeconds`.

### Compute and model life cycles

```
Cluster:    terminated | error ─start▶ pending ▶ running ─restart▶ restarting ▶ running
            running ─resize▶ resizing ▶ running;  active | error ─terminate▶ terminating ▶ terminated
Warehouse:  stopped ─start▶ starting ▶ running ─stop▶ stopping ▶ stopped
Workspace:  provisioning ▶ running | failed;  running ⇄ stopped;  failed ▶ provisioning | running
Model:      none ⇄ staging ▶ production ▶ archived ▶ none | staging;  production ▶ staging (rollback)
```

The control plane is simulated: an operation passes through the transitional states at once.

### Business rules (enforced by the use cases, not by the adapters)

* References stay inside one workspace: a job's cluster and SQL warehouse, and a model's experiment, must belong to the
  job's or model's workspace.
* Uniqueness within a workspace: notebook paths, table names (`catalog.schema.table`), experiment, model and data
  product names.
* Some objects cannot be deleted while they are in use or active:
  * a workspace that still contains objects;
  * a cluster or SQL warehouse that is active or used by jobs;
  * a notebook used by jobs (it cannot be moved either);
  * a job with active runs (its finished runs are deleted with it);
  * an active run;
  * an experiment that models refer to;
  * a model in production.
* Some attributes cannot be changed after creation: `workspaceId` of every object; catalog, schema, table name and
  type of a table; the workspace status (changed only by *SetWorkspaceStatus*).
* A model reaches `production` only from `staging`. Registering a new version resets its stage to `none`.
* A paused job cannot run.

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
| `Read` | Read everything and the KPIs |
| `Develop` | Create notebooks, jobs, tables, experiments and models; change and delete **your own**; start and stop **your own** clusters; run, cancel and repair **your own** jobs and runs; move your own models between `none` and `staging` |
| `Operate` | Start and stop **every** cluster and SQL warehouse; run, cancel and repair **every** job and run; report run states; sync data products; promote models to `production` and archive them |
| `Manage` | Maintain workspaces, clusters, SQL warehouses and data products; change and delete **everybody's** objects; delete runs; housekeeping and demo content |
| `Admin` | Users, roles and the audit log |

Scopes imply each other: Manage includes Operate, Operate includes Develop, and every scope includes Read.

| Built-in role (= XSUAA role template) | Scopes |
|---|---|
| `Viewer` | Read |
| `Developer` (default for new users) | Read, Develop |
| `Operator` | Read, Develop, Operate |
| `PlatformManager` | Read, Develop, Operate, Manage |
| `Administrator` | all (cannot be changed) |

You can add your own roles in *Administration → Roles*. Built-in roles cannot be deleted. There is always at least one
unlocked administrator: the last one cannot be deleted, locked or lose the Admin scope, either directly or by changing a
role.

### Login flow (`jwt` mode)

1. On the first start, `admin` is created. Its password comes from `adminPassword`; if that is empty, a generated
   password is logged **once**.
2. `POST /auth/login {username, password, tenant?}` returns `{access_token, token_type, expires_in, scope, user}`. The
   endpoint also accepts `application/x-www-form-urlencoded`.
3. Every REST and OData call then sends `Authorization: Bearer <token>`. Without a token the answer is `401`; without
   the needed scope it is `403`.
4. Passwords are stored as PBKDF2-HMAC-SHA256 hashes (120 000 iterations, salted, compared in constant time).
   Unknown users and wrong passwords get the same answer. After `maxFailedLogins` failed attempts the account is
   locked for `lockSeconds`.
5. `GET /auth/me` returns the caller, `PATCH /auth/me` changes your own profile, `POST /auth/password` changes your
   own password, and `POST /auth/logout` ends the session (tokens are stateless).

In the Fiori app the login dialog appears before any data is loaded, and the token is kept per browser tab. The user
menu offers *Edit Profile*, *Change Password* and *Sign Out*. Buttons are shown only when you have the scope for them.

### Audit log

Every change is written to the structured log and to the persistent audit log: logins, users and roles, every create,
update and delete, cluster starts and stops, job runs and their states, stage transitions, syncs and housekeeping.
Entries carry ids, states and the names of changed fields, never passwords, tokens or notebook sources. Each entry has
a category (`security`, `administration`, `configuration`, `development`, `operations`, `data`, `system`) and a
severity. Entries older than `logRetentionDays` are purged by the housekeeping worker.

---

## Internationalization (English, German)

* **UI**: [frontend/i18n/i18n.properties](frontend/i18n/i18n.properties) (English) and
  [i18n_de.properties](frontend/i18n/i18n_de.properties) (German), with all enum values translated (`enum_*`). The
  language comes from the user's profile, the EN/DE switch in the shell bar, or the browser.
* **Backend messages**: [domain/exceptions/messages.d](backend/source/uim/platform/databricks/domain/exceptions/messages.d)
  holds a catalog of every business message in English and German; a unit test checks that both catalogs have the
  same keys. Each request is answered in the language of its `Accept-Language` header or its `sap-language` parameter
  (the `Content-Language` header says which). The CLI takes `--lang=de` or follows `LANG`.
* Generic framework messages (missing scope, unknown property, …) are translated as well.

---

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | In the process | Tests and throw-away demos |
| `file` | One JSON snapshot (`dataFile`), written once per batch | Development; shared by server, CLI and GUI |
| `sqlite` / `database` | One SQLite file (`databaseFile`), WAL, one transaction per batch | Single node, larger data |
| `mongodb` | A MongoDB database (`mongoUri`, `mongoDatabase`) | Several instances, Kubernetes, SAP BTP |

A bound MongoDB service in `VCAP_SERVICES` (`uri`, `url` or `connectionString`) takes precedence over `mongoUri`.

---

## Project layout

```
databricks/
├─ mta.yaml                     SAP BTP deployment (backend, approuter, XSUAA, MongoDB, config service)
├─ backend/
│  ├─ dub.sdl                   configurations defaultRun (server), cli, gui, defaultTest
│  ├─ config/default.json       defaults (overridden by DATABRICKS_* env and VCAP_SERVICES)
│  ├─ source/app.d · cli.d · gui.d
│  ├─ source/uim/platform/databricks/
│  │  ├─ domain/                entities, types (ids, names, scopes), enumerations, exceptions + EN/DE catalog,
│  │  │                         services (compute, runs, models, roles)
│  │  ├─ ports/                 use cases, repositories, storages (unit of work), gateways, messaging, services
│  │  ├─ application/           DTOs, interactors (Manage*UseCase, AccessUseCase, HousekeepingUseCase),
│  │  │                         services (statistics, capabilities, demo data, support)
│  │  ├─ persistence/           repositories, storages (memory, file, SQLite, MongoDB), mappers, records
│  │  ├─ infrastructure/        configuration, security (JWT, PBKDF2), i18n, logging, monitoring, workers, container
│  │  └─ presentation/          odata (EDM model, engine), http (REST, auth, health), web (/app), cli, gui
│  └─ tests/databricks_flows.d  end-to-end flows on every storage
├─ frontend/                    Fiori 3 app: view/, controller/, fragment/, model/, i18n/, localService/, test/
├─ approuter/                   xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
└─ k8s/                         configmap, deployment (+PVC), service, secret.example
```

---

## Build and run

You need dmd 2.11x or ldc2 1.40+, dub, and libsqlite3 (`libsqlite3-dev`).

### Local development

```bash
cd databricks/backend
dub build                                   # → build/uim-databricks-platform-service
./build/uim-databricks-platform-service
# config/default.json: port 8104, storage file (data/databricks.json), authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8104/app/index.html   (sign in as admin; "Create Demo Content")
# OData:     http://localhost:8104/odata/v4/databricks/$metadata
# REST:      http://localhost:8104/api/v1/databricks/capabilities
# Health:    http://localhost:8104/health

# without login (development only), in SQLite
DATABRICKS_AUTH_MODE=open DATABRICKS_STORAGE=sqlite ./build/uim-databricks-platform-service

# MongoDB
DATABRICKS_STORAGE=mongodb DATABRICKS_MONGO_URI=mongodb://localhost:27017 ./build/uim-databricks-platform-service
```

### CLI

```bash
dub build --config=cli
./build/uim-databricks-cli help
./build/uim-databricks-cli seed
./build/uim-databricks-cli workspaces
./build/uim-databricks-cli clusters --workspace=analytics
./build/uim-databricks-cli cluster-start ml-cluster
./build/uim-databricks-cli run nightly-ingest --parameters='{"date":"2026-12-01"}'
./build/uim-databricks-cli runs --job=nightly-ingest
./build/uim-databricks-cli retry <run>
./build/uim-databricks-cli stage churn-classifier production
./build/uim-databricks-cli import-notebook etl.py /Repos/etl/etl --workspace=analytics
./build/uim-databricks-cli logs --severity=warning --lang=de
./build/uim-databricks-cli passwd admin 'new password 1'
./build/uim-databricks-cli list Jobs --filter="status eq 'paused'"     # generic entity commands
```

The CLI and the GUI (`dub build --config=gui`, GtkD 3) use the same container and storage as the server. With the
`file` and `sqlite` storages they share data with a running server.

### Container / Kubernetes / SAP BTP

```bash
# from databricks/
docker build -f backend/Dockerfile -t uim-platform/databricks .
docker run -p 8104:8104 -e DATABRICKS_JWT_SECRET=$(openssl rand -base64 48) \
  -e DATABRICKS_ADMIN_PASSWORD='change me now' -v databricks-data:/data uim-platform/databricks

cp k8s/secret.example.yaml k8s/secret.yaml   # fill in, never commit
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-databricks_2.0.0.mtar
```

On SAP BTP the XSUAA binding switches the service to `xsuaa` mode. Assign the role collections `DatabricksViewer`,
`DatabricksDeveloper`, `DatabricksOperator`, `DatabricksPlatformManager` and `DatabricksAdministrator`.

---

## APIs

### OData v4 — `/odata/v4/databricks`

Entity sets: `Workspaces`, `Clusters`, `Warehouses`, `Notebooks`, `Jobs`, `Runs` (read and delete), `Tables`,
`DataProducts`, `Experiments`, `Models`, `Users`, `Roles`, `LogEntries` (read only) and `Statistics` (singleton). Query
options: `$filter`, `$orderby`, `$top`, `$skip`, `$count`, `$search` and `$select`; `$batch` is supported.
`$metadata` includes Fiori UI annotations.

Unbound actions: `SetWorkspaceStatus`, `StartCluster`, `TerminateCluster`, `RestartCluster`, `ResizeCluster`,
`StartWarehouse`, `StopWarehouse`, `RunJob`, `CancelRun`, `RetryRun`, `SetRunState`, `SyncDataProduct`,
`TransitionModelStage`, `RegisterModelVersion`, `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`.

### REST — `/api/v1/databricks`

| Method | Path | |
|---|---|---|
| GET | `/<resource>[?$filter=…&$orderby=…&$top=…]` | `{count, resources}` |
| GET / POST / PUT / PATCH / DELETE | `/<resource>[/{id}]` | Resources: `workspaces`, `clusters`, `warehouses`, `notebooks`, `jobs`, `jobruns`, `tables`, `dataproducts`, `experiments`, `models`, `users`, `roles`, `logs` |
| POST | `/workspaces/{id}/status` `{status}` | Start or stop a workspace |
| POST | `/clusters/{id}/start` · `terminate` · `restart` · `resize {numWorkers}` | |
| POST | `/warehouses/{id}/start` · `stop` | |
| POST | `/jobs/{id}/run` `{parameters?}` | → 201, the run |
| POST | `/jobruns/{id}/cancel` · `retry` · `state {state, message?}` | |
| POST | `/dataproducts/{id}/sync` | |
| POST | `/models/{id}/stage {stage}` · `versions {source?}` | |
| POST | `/users/{id}/unlock` | |
| GET | `/workspaces/{id}/clusters` · `warehouses` · `notebooks` · `jobs` · `tables`, `/jobs/{id}/runs`, `/experiments/{id}/models` | Children |
| POST | `/housekeeping` · `/logs/purge` · `/demo-data` | |
| GET | `/statistics` · `/capabilities` · `/meta` | |

Errors have the form `{"error": {code, message, requestId, target}}` with the status 400, 401, 403, 404, 409, 413, 422
or 500. The message is in the caller's language.

### Auth and health

`GET /auth/config` (public), `POST /auth/login`, `GET|PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`, and
`GET /health` (also `/api/v1/health`, with the housekeeping metrics).

---

## Configuration

Values are applied in this order, each overriding the one before: built-in defaults, then `config/default.json`, then
`config/<UIM_PROFILE>.json`, then `DATABRICKS_<KEY>` environment variables, then `VCAP_SERVICES` (the user-provided
service `databricks-config`, and the `mongodb` and `xsuaa` bindings), then CLI options.

| Key (env) | Default | |
|---|---|---|
| `port` (`DATABRICKS_PORT`) | 8104 | |
| `storage` | `file` | `memory` \| `file` \| `sqlite` (`database`) \| `mongodb` |
| `dataFile` / `databaseFile` | `data/databricks.json` / `.db` | |
| `mongoUri` / `mongoDatabase` | `mongodb://127.0.0.1:27017` / `uim_databricks` | |
| `authMode` | `jwt` | `open` \| `jwt` (XSUAA is detected) |
| `jwtSecret` (`DATABRICKS_JWT_SECRET`) | – | ≥ 32 characters; if empty, a random secret is used and tokens end with the process |
| `tokenTtlSeconds` | 3600 | |
| `adminUser` / `adminPassword` | `admin` / – | The first administrator |
| `passwordIterations`, `maxFailedLogins`, `lockSeconds`, `minPasswordLength` | 120000, 5, 900, 10 | |
| `maxNotebookBytes` | 1 MiB | |
| `runRetentionDays` / `logRetentionDays` | 30 / 30 | |
| `housekeepingIntervalSeconds` | 300 | 0 = only on demand |
| `workerTenants` | `["default"]` | |
| `defaultLanguage` | `en` | `en` \| `de` |
| `frontendDir` | `../frontend` | `""` on BTP (the approuter serves the app) |

`uim-databricks-cli config` shows the effective configuration with secrets masked.

---

## Tests

```bash
cd databricks/backend
dub test        # unit tests of every module + tests/databricks_flows.d (memory, file, SQLite)
DATABRICKS_TEST_MONGO_URI=mongodb://localhost:27017 dub test     # also MongoDB
# frontend (served by the backend):
#   http://localhost:8104/app/test/unit/unitTests.qunit.html
#   http://localhost:8104/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

## License

Apache 2.0 — © 2018-2026 Ozan Nurettin Süel (UI-Manufaktur UG *R.I.P*)
