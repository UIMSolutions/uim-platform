# NAF v4 Architecture Description — UIM Logistics Management Service

This is the architecture description of the UIM Logistics Management Service, organized along the grid of the NATO
Architecture Framework v4 (NAF v4). The implementation has three parts: a D/vibe.d backend ([backend/](backend/)), an
SAP Fiori 3 / OpenUI5 frontend ([frontend/](frontend/)) and an approuter ([approuter/](approuter/)). It is deployed
with [mta.yaml](mta.yaml), the manifests in [k8s/](k8s/), or a container image. The diagrams are in [uml.md](uml.md).

| Item | Value |
|---|---|
| Architecture | UIM Logistics Management Service 2.0.0 |
| Purpose | Plan and execute logistics: carriers and locations; freight orders, shipments, deliveries with items; warehouse orders and tasks with confirmation. Includes identity and access management |
| Scope | One service for a set of tenants (data is separated by tenant id) |
| Reference | Common transportation and warehouse management concepts (freight order, shipment, delivery, warehouse order, warehouse task, storage bin) |

## 1. Grid mapping

| NAF v4 view | Section | Content |
|---|---|---|
| C1 Capability taxonomy | 2 | Capabilities of the service |
| C2 Enterprise vision | 2 | Goals and constraints |
| C4 / L4 Processes | 3 | Maintaining, planning, executing, monitoring, administering |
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
Logistics Management
├─ C1 Master data
│  ├─ C1.1 Carriers                    unique codes, transport modes, contact; active / inactive / suspended
│  └─ C1.2 Locations                   warehouses, distribution centers, plants, hubs, ports, customers, suppliers
├─ C2 Transportation
│  ├─ C2.1 Freight orders              origin → destination, carrier and mode, load, planned and actual times
│  └─ C2.2 Shipments                   inbound / outbound per location and partner, tracking number
├─ C3 Deliveries
│  ├─ C3.1 Deliveries                  partner, address, planned date, overdue detection
│  └─ C3.2 Delivery items              products, quantities, units, weight and volume totals
├─ C4 Warehouse
│  ├─ C4.1 Warehouse orders            per warehouse and delivery, assignment, due date, progress
│  └─ C4.2 Warehouse tasks             picking, packing, putaway, transfer, counting; bins; confirmation with differences
├─ C5 Identity and access management   built-in login (JWT), users, roles, scopes, XSUAA integration, lockout
├─ C6 Auditing and monitoring          audit log, KPIs, health, housekeeping metrics
└─ C7 Internationalization             English and German UI and messages
```

### C2 — Enterprise vision

| Goal | Measure |
|---|---|
| One consistent document flow | Number ranges, status networks per document, and status changes that ripple (delivered freight orders deliver shipments and deliveries; shipping a shipment ships its deliveries; tasks complete their order) |
| Only feasible plans | Planning checks the carrier (active, offers the mode) and the dates; shipping checks that every delivery is packed |
| Warehouse accuracy | Bin rules per task type; confirmed quantities and their differences are recorded and logged as warnings |
| Visibility | KPIs (open, in transit, overdue, confirmed in 24 h) on the overview; open deliveries with overdue ones first |
| Traceability | Every change and status change is in the audit log with actor, subject and changed fields |
| Least privilege | Five scopes: Read, Execute (operators), Plan (planners), Configure (master data), Admin |

Constraints: the service runs on SAP BTP, on Kubernetes or standalone. Products and partners are references (ids and
names), not master data of this service. Carrier connectivity (EDI, tracking APIs) and route optimization are outside
its scope.

## 3. Processes (C4 / L4)

| Process | Actors | Steps |
|---|---|---|
| P1 Maintain master data | Logistics manager (Configure) | Create carriers with their transport modes, suspend or reactivate them; create locations with type and address |
| P2 Plan transportation | Transport planner (Plan) | Create a freight order (draft), assign carrier and dates, plan it; create shipments for it |
| P3 Plan deliveries | Transport planner (Plan) | Create deliveries with items, assign them to shipments, create a warehouse order and its tasks, release it |
| P4 Execute in the warehouse | Warehouse operator (Execute) | Start and confirm tasks (with the actual quantity and bin); the order completes; set the delivery to picking and packed |
| P5 Execute transportation | Warehouse operator / planner (Execute) | Ship the shipment (ships its deliveries), set the freight order in transit and delivered (delivers everything it carries) |
| P6 Monitor | Viewer (Read) | KPIs, overdue deliveries, order progress, task differences |
| P7 Administer | Administrator (Admin) | Users, roles and scopes; unlock accounts; review and purge the audit log |
| P8 Housekeeping | Worker (system) | Purge old audit log entries, remove documents cancelled longer than the retention |

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Consumers | Functions |
|---|---|---|---|
| S1 OData v4 | `/odata/v4/logistics` ($metadata with UI annotations, $batch) | Fiori app, integration tools | CRUD of 11 entity sets, the Statistics singleton, 11 unbound actions (`SetFreightOrderStatus`, `ConfirmWarehouseTask`, …) |
| S2 REST | `/api/v1/logistics` | Applications, scripts, CI/CD | The same operations as resources; `/status` and `/confirm` sub-resources, children |
| S3 Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout` | Fiori app, clients | Built-in login, profile, password |
| S4 Health | `/health`, `/api/v1/health` | CF / Kubernetes probes | Liveness, configuration summary, housekeeping metrics |
| S5 CLI / GUI | `uim-logistics-cli`, GtkD browser | Administrators, scripts | All operations against the same storage |

All channels use one engine (the OData engine over the driving ports), so they behave the same way.

## 5. Logical / operational viewpoint (L2 / L3)

```
 [Browser: Fiori app]   ──HTTPS──▶ [Approuter (XSUAA)] ──HTTPS + JWT──▶ [Logistics service]
 [Scanner / application]──HTTPS + JWT (scope Execute)──────────────────▶ [Logistics service]
 [Script / CI]          ──HTTPS + JWT──────────────────────────────────▶ [Logistics service]
 [Logistics service]    ──▶ [Document store: memory | JSON file | SQLite | MongoDB]
 [Logistics service]    ──▶ [Structured log (stdout)]
```

| Exchange | From → To | Content | Protocol |
|---|---|---|---|
| IE1 | UI → service | Entity reads and writes, actions | OData v4 JSON over HTTPS, `Accept-Language` |
| IE2 | UI → auth | Credentials → access token | JSON over HTTPS |
| IE3 | Scanner / application → service | Task confirmation (quantity, bin), status changes | JSON over HTTPS |
| IE4 | Approuter → service | Requests forwarded with the XSUAA token | HTTPS, `Authorization: Bearer` |
| IE5 | Service → store | Records (flat JSON documents per collection `lgm.*` and tenant) | In-process, file I/O, SQLite, MongoDB wire protocol |
| IE6 | Service → log | Audit events and service events | JSON lines |

## 6. Logical data model (L7)

| Entity | Key | Main attributes | Relations |
|---|---|---|---|
| Carrier | id | name, code (unique), status, transportModes, contact, address, taxId | freight orders |
| Location | id | name, code (unique), locationType, status, address | documents (origin, destination, location, warehouse) |
| FreightOrder | id | number (unique, immutable), status, statusMessage, transportMode, weightKg, volumeM3, planned and actual departure / arrival | origin and destination location, carrier?; shipments |
| Shipment | id | number, direction, status, partner, trackingNumber, plannedDate, actualDate | location, freight order?; deliveries |
| Delivery | id | number, direction, status, partner, deliveryAddress, plannedDate, actualDate | location, shipment?; items, warehouse orders |
| DeliveryItem | id | itemNumber, productId, productDescription, quantity, unit, weightKg, volumeM3 | delivery (immutable) |
| WarehouseOrder | id | number, status, assignedTo, dueAt | warehouse location, delivery?; tasks |
| WarehouseTask | id | number, taskType, status, sourceBin, destinationBin, product, quantity, confirmedQuantity, confirmedAt | warehouse order (immutable) |
| UserAccount | id (user name) | displayName, email, language, passwordHash, roles, lock state | roles |
| Role | id | name, scopes, builtIn | assigned to users |
| LogEntry | id | category, severity, eventType, subject, message, details | actor = createdBy |

Every entity also carries `tenantId`, `createdAt`, `createdBy`, `updatedAt` and `updatedBy`.

## 7. Resource viewpoint (P1 / P2)

| Component | Type | Responsibility |
|---|---|---|
| `domain/*` | D modules | Entities and their rules, status networks, number ranges, value rules (codes, bins, units), roles, EN/DE catalog |
| `ports/*` | D interfaces | Driving use case ports, driven repository, gateway, messaging and unit of work ports |
| `application/*` | D classes | Interactors (master data, transportation, deliveries, warehouse, access, housekeeping) with authorization, cross-document rules and auditing; statistics, capabilities, demo data |
| `persistence/*` | D classes | Generic document repository, compile-time entity mapping, batching file store, SQLite store, MongoDB store |
| `infrastructure/*` | D classes | Configuration layering, JWT issuing, PBKDF2 hashing, language middleware, audit trail, housekeeping worker, composition root |
| `presentation/*` | D classes | EDM model, OData engine and row builders, REST, auth, health, static Fiori app, CLI, GtkD GUI |
| `frontend/` | OpenUI5 app | Shell (side navigation, EN/DE switch, user menu), 6 pages (Overview, Transportation, Deliveries, Warehouse, Master Data, Administration), 8 maintenance dialogs, status and confirmation dialogs, session model, i18n |
| `approuter/` | Node.js | XSUAA login, CSRF, routing to the service, serving the app on BTP |

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry): `mta.yaml`

* The module `logistics-srv` is built with ldc2 and runs on the binary buildpack. It uses `LOGISTICS_STORAGE=mongodb`
  and has a health check on `/health`.
* The module `logistics-approuter` serves the frontend and forwards the token.
* Resources: `logistics-xsuaa` (configured by `xs-security.json`: scopes Read, Execute, Plan, Configure, Admin; five
  role templates and role collections), `logistics-mongodb` (an existing service) and `logistics-config` (a
  user-provided service with runtime overrides).

### Kubernetes: `k8s/`

* A ConfigMap holds the `LOGISTICS_*` settings (port 8119, MongoDB storage, JWT login), and an optional Secret (from
  `secret.example.yaml`) holds the JWT secret, the admin password and the MongoDB URI.
* The Deployment has probes on `/health` and resource limits; with MongoDB it can scale out. A ClusterIP Service
  exposes port 8119.

### Container

* `backend/Dockerfile` builds in two stages: ldc build, then an Ubuntu runtime with libsqlite3, a non-root user,
  port 8119 and a `/data` volume.

## 9. Standards profile (A8)

| Area | Standard |
|---|---|
| API | OData v4.0 (JSON format, CSDL XML, $batch), REST/JSON, HTTP/1.1 |
| UI | SAP Fiori 3 design (sap_fiori_3 theme), OpenUI5 1.120 |
| Security | OAuth 2.0 bearer tokens, JWT (RFC 7519), HS256 / RS256, PBKDF2 (RFC 8018), XSUAA scopes |
| Data | ISO 8601 dates and timestamps (UTC), ISO 3166 country codes, JSON (RFC 8259) |
| i18n | BCP 47 language tags, `Accept-Language` / `Content-Language`, `.properties` resource bundles |
| Deployment | MTA (SAP), Kubernetes manifests, OCI container images |

## 10. Security and constraints

| Topic | Measure |
|---|---|
| Authentication | XSUAA (RS256) on BTP; otherwise the built-in login (HS256, `jwtSecret` ≥ 32 characters, TTL 1 h). The `open` mode is for development only, and the UI warns about it |
| Authorization | Scopes on entity sets and actions (engine) and again in every use case. Status changes need Execute, cancelling Plan, carrier status Configure, warehouse order status Plan |
| Passwords | PBKDF2-HMAC-SHA256 (120 000 iterations, random salt), constant-time compare, policy of at least 10 characters and not only digits |
| Brute force | Accounts are locked temporarily after 5 failed logins (15 min); unknown users and wrong passwords get the same answer |
| Administration safety | The last unlocked administrator cannot be removed, locked or lose Admin; the scopes of the built-in Administrator role are fixed |
| Data protection | Responses never contain password hashes; the audit log carries ids and field names, never secrets; partner data is limited to ids, names and the delivery address; cancelled documents are removed after `cancelledRetentionDays` |
| Input | Payloads are validated against the EDM (unknown or immutable properties); value rules for ids, codes, numbers, bins, units, countries, phone numbers, e-mail addresses, amounts and dates; request limit 1 MiB |
| Secrets | `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored |
| Tenancy | Every record is keyed by tenant; the tenant comes from the token (`zid`) |

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal / clean architecture under `backend/source/uim/platform/logistic_management/` | Business rules can be tested without HTTP or storage, and adapters can be replaced |
| AD2 | Status networks as pure domain functions (`domain/services/transitions.d`) | One definition for the use cases, the CLI and the tests; the UI mirrors it to offer only valid next statuses |
| AD3 | Status changes are actions, not PATCHes; status is computed in the EDM | Side effects (actual times, rippling to children, task queues) always run, and need their own scopes |
| AD4 | Delivery items and warehouse tasks are entities of their own | The generic mapper persists flat records; items and tasks get their own scopes, filters and audit entries |
| AD5 | The warehouse order status follows its tasks | Operators only confirm tasks; progress and completion need no extra step |
| AD6 | Document numbers from per-type number ranges, immutable | Readable references for people and partners, independent of technical ids |
| AD7 | One OData engine for OData, REST, CLI and GUI | Validation, authorization and messages are the same everywhere |
| AD8 | A generic document store (memory, file, SQLite, MongoDB) with compile-time entity mapping | One code path for four storages; a new attribute is persisted without mapping code |
| AD9 | Built-in JWT login next to XSUAA | Runs outside BTP with real users and roles; tokens use XSUAA-compatible claims |
| AD10 | uim-framework 26.11.3 (`uim.service`), not 26.12.1 | 26.12.1 changes the audit timestamps of `TenantEntity` to `SysTime` and breaks the shared service template; upgrade together with the other platform services |
