# UIM Logistics Management Service

A service for **transportation, delivery and warehouse logistics**. You maintain **carriers** and **locations**, plan
**freight orders** from an origin to a destination with a carrier, bundle **deliveries** into **shipments**, and run
**warehouse orders** with picking, packing, putaway, transfer and counting **tasks**. Status changes ripple through
the documents: a delivered freight order delivers its shipments and their deliveries, and confirming the last task
completes its warehouse order. The service has a built-in login (JWT) with users and roles, an audit log, and a UI in
English and German.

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

### Master data

| Resource | Purpose |
|---|---|
| **Carrier** | A freight forwarder or haulier with a unique **code** (`DHL`), the **transport modes** it offers (`road`, `rail`, `sea`, `air`, `inlandWaterway`), contact and address. Status `active`, `inactive` or `suspended` (e.g. missing insurance). Only active carriers take new freight orders. |
| **Location** | A place that documents refer to, with a unique code and a type: `warehouse`, `distributionCenter`, `plant`, `hub`, `port`, `customer`, `supplier`. Warehouses and distribution centers run warehouse orders. Inactive locations take no new documents. |

### Documents

Every document has a number from its **number range** (`FO-`, `SH-`, `DL-`, `WO-`, `WT-` and six digits). An empty
number on create takes the next one; numbers are unique and cannot be changed.

| Document | Purpose | Status network |
|---|---|---|
| **Freight order** | A transport from an origin to a destination location, with carrier, transport mode, weight, volume, planned departure and arrival and an optional status note. Actual departure and arrival are recorded. | `draft → planned → inTransit → delivered`; `planned → draft`; `draft`, `planned → cancelled` |
| **Shipment** | Inbound or outbound goods of a location for a partner, optionally carried by a freight order, with a tracking number. | `created → inProgress → shipped → delivered`; until `inProgress → cancelled` |
| **Delivery** | Goods for (outbound) or from (inbound) a partner at a location, optionally in a shipment, with a delivery address, a planned date and **items** (product, quantity, unit, weight, volume; item numbers `000010`, `000020`, …). | `created → picking → packed → shipped → delivered`; until `packed → cancelled` |
| **Warehouse order** | Work in a warehouse or distribution center, usually for a delivery (its location is the default), assigned to a worker, with a due date and **progress** (done tasks / all tasks). | `created → released → inProgress → completed`; until `inProgress → cancelled` |
| **Warehouse task** | One move of a product: `picking`, `packing`, `putaway`, `transfer` or `counting`, with source and destination **bins** and a quantity. **Confirming** records the confirmed quantity; a difference to the planned quantity is logged as a warning. | `created → queued → inProgress → confirmed`; `created → inProgress`; until `inProgress → cancelled` |

### Business rules (enforced by the use cases, not by the adapters)

* **Planning** a freight order needs an active carrier that offers its transport mode, and both planned dates
  (departure not after arrival). Origin and destination differ and are active locations.
* `inTransit` records the actual departure, `delivered` the actual arrival. A **delivered freight order delivers**
  its shipped shipments and their deliveries.
* **Shipping a shipment** needs at least one delivery, and all of them packed; they are shipped with it.
* A **delivery** takes items only while `created`; picking needs at least one item. It cannot be cancelled or deleted
  while it has open (or, for deleting, any) warehouse orders.
* A **warehouse order** needs a warehouse or distribution center. **Releasing** needs tasks and queues them;
  cancelling cancels its open tasks; deleting deletes its tasks. Its status follows its tasks: the first started task
  sets it `inProgress`, the last confirmed or cancelled task `completed`.
* **Bins**: picking, transfer and counting need a source bin, putaway and transfer a destination bin, and a transfer
  moves to a different bin. Tasks of an order that is not released cannot start. A queued task can be confirmed in
  one step (scan and confirm).
* **Cancelling** a document releases its children (a cancelled freight order releases its shipments, a cancelled
  shipment its deliveries). Documents can be **changed** only in their early statuses and **deleted** only when new or
  cancelled.
* A delivery is **overdue** when it is open and the day of its planned date has passed.
* **Housekeeping** purges the audit log after `logRetentionDays` and removes documents cancelled more than
  `cancelledRetentionDays` ago.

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
| `Read` | Read master data, documents, the KPIs |
| `Execute` | Status changes of documents (ship, deliver, start and confirm warehouse tasks) |
| `Plan` | Create, change and delete documents and items; **cancel** documents; warehouse order status. Includes `Execute` |
| `Configure` | Carriers (and their status) and locations; housekeeping and demo content. Includes `Plan` |
| `Admin` | Users, roles, the audit log |

Every scope includes Read; Configure includes Plan, and Plan includes Execute.

| Built-in role (= XSUAA role template) | Scopes |
|---|---|
| `Viewer` (default for new users) | Read |
| `WarehouseOperator` | Read, Execute |
| `TransportPlanner` | Read, Execute, Plan |
| `LogisticsManager` | Read, Execute, Plan, Configure |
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
update and delete, status changes, task confirmations, purges and housekeeping. Each entry has a category
(`security`, `administration`, `masterData`, `transportation`, `delivery`, `warehouse`, `system`) and a severity.
Cancellations and quantity differences are warnings.

---

## Internationalization (English, German)

* **UI**: [frontend/i18n/i18n.properties](frontend/i18n/i18n.properties) (English) and
  [i18n_de.properties](frontend/i18n/i18n_de.properties) (German) have the same keys, and every enum value is
  translated (`enum_*`). The language comes from the user's profile, the EN/DE switch in the shell bar, or the browser.
* **Backend messages**:
  [domain/exceptions/messages.d](backend/source/uim/platform/logistic_management/domain/exceptions/messages.d) holds
  every business message in English and German; a unit test checks that both catalogs have the same keys. Each
  request is answered in the language of its `Accept-Language` header or `sap-language` parameter. The CLI takes
  `--lang=de` or follows `LANG`.

---

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | In the process | Tests and throw-away demos |
| `file` | One JSON snapshot (`dataFile`), written once per batch | Development; shared by server, CLI and GUI |
| `sqlite` / `database` | One SQLite file (`databaseFile`), WAL, one transaction per batch | Single node, larger data |
| `mongodb` | A MongoDB database (`mongoUri`, `mongoDatabase`), collections `lgm.*` | Several instances, Kubernetes, SAP BTP |

A bound MongoDB service in `VCAP_SERVICES` takes precedence over `mongoUri`.

---

## Project layout

```
logistic-management/
├─ mta.yaml                     SAP BTP deployment (backend, approuter, XSUAA, MongoDB, config service)
├─ backend/
│  ├─ dub.sdl                   configurations defaultRun (server), cli, gui, defaultTest
│  ├─ config/default.json       defaults (overridden by LOGISTICS_* env and VCAP_SERVICES)
│  ├─ source/app.d · cli.d · gui.d
│  ├─ source/uim/platform/logistic_management/
│  │  ├─ domain/                entities, types (ids, names, scopes), enumerations, exceptions + EN/DE catalog,
│  │  │                         services (status networks, roles)
│  │  ├─ ports/                 use cases, repositories, storages (unit of work), gateways, messaging, services
│  │  ├─ application/           DTOs, use cases (master data, transportation, deliveries, warehouse, access,
│  │  │                         housekeeping), services (statistics, capabilities, demo data, support)
│  │  ├─ persistence/           repositories, storages (memory, file, SQLite, MongoDB), mappers, records
│  │  ├─ infrastructure/        configuration, security (JWT, PBKDF2), i18n, logging, monitoring, workers, container
│  │  └─ presentation/          odata (EDM model, engine), http (REST, auth, health), web (/app), cli, gui
│  └─ tests/logistics_flows.d   end-to-end flows on every storage
├─ frontend/                    Fiori 3 app: view/, controller/, fragment/, model/, i18n/, localService/, test/
├─ approuter/                   xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
└─ k8s/                         configmap, deployment, service, secret.example
```

The Fiori app has six pages: *Overview* (KPIs, open deliveries with overdue ones first, demo content, clean-up),
*Transportation* (freight orders, shipments), *Deliveries* (deliveries, items), *Warehouse* (orders with progress,
tasks with confirmation), *Master Data* (carriers, locations) and *Administration* (users, roles, audit log). The
*Set Status* dialog offers only the next statuses of the status network.

---

## Build and run

You need dmd 2.11x or ldc2 1.40+, dub, and libsqlite3 (`libsqlite3-dev`).

### Local development

```bash
cd logistic-management/backend
dub build                                   # → build/uim-logistics-platform-service
./build/uim-logistics-platform-service
# config/default.json: port 8119, storage file (data/logistics.json), authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8119/app/index.html   (sign in as admin; "Create demo content")
# OData:     http://localhost:8119/odata/v4/logistics/$metadata
# REST:      http://localhost:8119/api/v1/logistics/capabilities
# Health:    http://localhost:8119/health

# without login (development only), in SQLite
LOGISTICS_AUTH_MODE=open LOGISTICS_STORAGE=sqlite ./build/uim-logistics-platform-service

# MongoDB
LOGISTICS_STORAGE=mongodb LOGISTICS_MONGO_URI=mongodb://localhost:27017 ./build/uim-logistics-platform-service
```

The demo content is a small network: a warehouse in Walldorf, a distribution center and the port in Hamburg, a
customer in Munich and a supplier in Lyon; four carriers (one suspended); three freight orders (in transit, planned,
draft); two shipments; four deliveries with items in different stages (one overdue); and two warehouse orders with
picking and putaway tasks.

### CLI

```bash
dub build --config=cli
./build/uim-logistics-cli help
./build/uim-logistics-cli seed
./build/uim-logistics-cli freight-orders --status=planned
./build/uim-logistics-cli freight-order-status fo-hh planned --lang=de             # rejected: no carrier (German message)
./build/uim-logistics-cli deliveries --overdue
./build/uim-logistics-cli add-item dl-lyon P-100 12 --unit=PC --weight=40
./build/uim-logistics-cli warehouse-order-status wo-lyon released
./build/uim-logistics-cli confirm wt-rhein-2 --quantity=3                          # logs the difference
./build/uim-logistics-cli tasks --order=wo-rhein
./build/uim-logistics-cli logs --severity=warning --lang=de
./build/uim-logistics-cli list Deliveries --filter="overdue eq true"                # generic entity commands
```

The CLI and the GUI (`dub build --config=gui`, GtkD 3) use the same container and storage as the server. With the
`file` and `sqlite` storages they share data with a running server.

### Container / Kubernetes / SAP BTP

```bash
# from logistic-management/
docker build -f backend/Dockerfile -t uim-platform/logistic-management .
docker run -p 8119:8119 -e LOGISTICS_JWT_SECRET=$(openssl rand -base64 48) \
  -e LOGISTICS_ADMIN_PASSWORD='change me now' -v logistics-data:/data uim-platform/logistic-management

cp k8s/secret.example.yaml k8s/secret.yaml   # fill in, never commit
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-logistics_2.0.0.mtar
```

On SAP BTP the XSUAA binding switches the service to `xsuaa` mode. Assign the role collections `LogisticsViewer`,
`LogisticsWarehouseOperator`, `LogisticsTransportPlanner`, `LogisticsManager` and `LogisticsAdministrator`.

---

## APIs

### OData v4 — `/odata/v4/logistics`

Entity sets: `Carriers`, `Locations`, `FreightOrders`, `Shipments`, `Deliveries`, `DeliveryItems`, `WarehouseOrders`,
`WarehouseTasks`, `Users`, `Roles`, `LogEntries` (read only) and `Statistics` (singleton). Query options: `$filter`
(incl. `in`, `contains`, …), `$orderby`, `$top`, `$skip`, `$count`, `$search` and `$select`; `$batch` is supported.
`$metadata` includes Fiori UI annotations. Status, names of referenced objects, counts, totals, progress and
`overdue` are computed.

Unbound actions: `SetCarrierStatus`, `SetFreightOrderStatus` (with `message`), `SetShipmentStatus`,
`SetDeliveryStatus`, `SetWarehouseOrderStatus`, `SetWarehouseTaskStatus`, `ConfirmWarehouseTask` (`quantity`,
`destinationBin`), `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`.

### REST — `/api/v1/logistics`

| Method | Path | |
|---|---|---|
| GET | `/<resource>[?$filter=…&$orderby=…&$top=…]` | `{count, resources}` |
| GET / POST / PUT / PATCH / DELETE | `/<resource>[/{id}]` | Resources: `carriers`, `locations`, `freightorders`, `shipments`, `deliveries`, `deliveryitems`, `warehouseorders`, `warehousetasks`, `users`, `roles`, `logs` (read) |
| POST | `/<document>/{id}/status {status}` | `carriers`, `freightorders` (+ `message`), `shipments`, `deliveries`, `warehouseorders`, `warehousetasks` |
| POST | `/warehousetasks/{id}/confirm {quantity?, destinationBin?}` | |
| POST | `/users/{id}/unlock` | |
| GET | `/carriers/{id}/freightorders`, `/freightorders/{id}/shipments`, `/shipments/{id}/deliveries`, `/deliveries/{id}/items` · `warehouseorders`, `/warehouseorders/{id}/tasks` | Children |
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
`config/<UIM_PROFILE>.json`, then `LOGISTICS_<KEY>` environment variables, then `VCAP_SERVICES` (the user-provided
service `logistics-config`, and the `mongodb` and `xsuaa` bindings), then CLI options.

| Key (env) | Default | |
|---|---|---|
| `port` (`LOGISTICS_PORT`) | 8119 | |
| `storage` | `file` | `memory` \| `file` \| `sqlite` (`database`) \| `mongodb` |
| `dataFile` / `databaseFile` | `data/logistics.json` / `.db` | |
| `mongoUri` / `mongoDatabase` | `mongodb://127.0.0.1:27017` / `uim_logistics` | |
| `authMode` | `jwt` | `open` \| `jwt` (XSUAA is detected) |
| `jwtSecret` (`LOGISTICS_JWT_SECRET`) | – | ≥ 32 characters; if empty, a random secret is used and tokens end with the process |
| `tokenTtlSeconds` | 3600 | |
| `adminUser` / `adminPassword` | `admin` / – | The first administrator |
| `passwordIterations`, `maxFailedLogins`, `lockSeconds`, `minPasswordLength` | 120000, 5, 900, 10 | |
| `maxRequestBytes` | 1 MiB | |
| `logRetentionDays` | 30 | Audit log |
| `cancelledRetentionDays` | 90 | Cancelled documents; 0 keeps them |
| `housekeepingIntervalSeconds` | 300 | 0 = only on demand |
| `workerTenants` | `["default"]` | |
| `defaultLanguage` | `en` | `en` \| `de` |
| `frontendDir` | `../frontend` | `""` on BTP (the approuter serves the app) |

`uim-logistics-cli config` shows the effective configuration with secrets masked.

---

## Tests

```bash
cd logistic-management/backend
dub test        # unit tests of every module + tests/logistics_flows.d (memory, file, SQLite)
LOGISTICS_TEST_MONGO_URI=mongodb://localhost:27017 dub test     # also MongoDB
# frontend (served by the backend):
#   http://localhost:8119/app/test/unit/unitTests.qunit.html
#   http://localhost:8119/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

## License

Apache 2.0 — © 2018-2026 Ozan Nurettin Süel (UI-Manufaktur UG *R.I.P*)
