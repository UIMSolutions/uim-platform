# NAF v4 Architecture Description — Advanced Event Mesh Service

| | |
|---|---|
| Architecture | UIM Advanced Event Mesh Service 2.0 |
| Scope | event brokers, messaging, schemas, mesh bridges, identity and access, multi tenancy |
| Status | Implemented (backend, Fiori UI, approuter, MTA) |

## 1. NAF v4 Grid Mapping

| NAF v4 viewpoint | Section | Main content |
|---|---|---|
| C1 Capability Taxonomy, C2 Enterprise Vision | 2 | what the service enables, goals and principles |
| S1/S3 Service Taxonomy and Interfaces | 3 | REST, OData v4, auth, CLI |
| L2 Logical Scenario, L4 Logical Activities | 4 | nodes, roles |
| Lr Logical Resources | 5 | hexagonal layers |
| P Physical Resources | 6 | Cloud Foundry, containers, Kubernetes |
| L7 Logical Data Model | 7 | entities and their relations |
| Ar Architecture Rationale | 8 | decisions |

## 2. Capability View

```
Advanced Event Mesh
├── C1.1 Broker Management     brokers with status, class, region and limits
├── C1.2 Messaging
│   ├── topics, topic filters, selectors, subscriptions
│   ├── queues with limits, redelivery, dead message queue
│   └── publish, receive, acknowledge, reject
├── C1.3 Event Portal
│   ├── schemas with versions and lifecycle, payload checks
│   └── applications with permitted topics
├── C1.4 Mesh                  bridges between brokers, multi-hop, ring-safe
├── C1.5 Identity and Access   built-in login or XSUAA, users, roles, scopes, audit log
├── C1.6 Multi Tenancy         onboard, suspend, offboard; plans and quotas
├── C1.7 User Assistance       search, notifications, key figures, help, language, settings
└── C1.8 File Storage          schemas, sample payloads and documents per tenant
```

**Goal**: applications exchange events without knowing each other, and operators see what happened to every message.

**Principles**: the domain is free of frameworks; all adapters share one model and the same use cases; every message text is localized; tenants are isolated; changes are audited.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Mesh Management | OData `BrokerServices`, `Queues`, `Topics`, `Subscriptions`, `EventApplications`, `MeshBridges`; REST | Fiori UI, tools |
| S2 Messaging | OData actions `PublishMessage`, `ReceiveMessage`, `AcknowledgeMessage`, `RejectMessage`; REST; CLI | applications, Fiori UI |
| S3 Event Portal | OData `EventSchemas`; REST `/schemas` | designers |
| S4 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S5 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S6 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | Fiori shell header |
| S8 File Storage | REST `/files`, console `/ui/files` | operators, tools |
| S9 Web Console | `/ui` (tabler.io, htmx; en/de) | operators, administrators |
| S7 Operations | `/health`, `RunHousekeeping`, `PurgeQueue`, `PurgeLogs`, housekeeping worker | platform, operators |

| Service | Input | Output | Rules |
|---|---|---|---|
| Publish | broker, topic or queue, payload, properties | delivered and rejected copies, brokers reached | scope Publish; schema, size, permitted topics, daily quota |
| Receive | queue or subscription | the next message | scope Publish; priority, then age |
| Maintain mesh object | attributes | object with key figures | scope Manage; unique names, quotas, references exist |
| Upload file | name, content, folder, broker | file with SHA-256 | scope Manage; size limit; delete by uploader or Admin |
| Login | user, password, tenant | JWT with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, scope Admin |

## 4. Operational View

```
[Browser]                  --HTTPS--> [Approuter (XSUAA)] --JWT--> [Event mesh service] --> [MongoDB | SQLite | JSON file]
[Publisher / consumer app] --REST/OData + JWT-------------------> [Event mesh service]
[Operator CLI]             --shared storage---------------------> [MongoDB | SQLite | JSON file]
```

Without the approuter, the service serves the Fiori app under `/app` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse the mesh, messages and key figures |
| Publisher | Read, Publish | publish and consume messages |
| Operator | Read, Publish, Manage | maintain the mesh, purge queues, housekeeping |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | entities, enumerations, topic matching, selectors, schema checks, quotas, roles, message catalog (en/de) |
| Ports | driving: use cases and services; driven: repositories, unit of work, file storage, clock, password hasher, token issuer, audit trail |
| Application | use cases for resources, messaging, tenants, access, housekeeping; search, notifications, statistics, demo data |
| Persistence | repositories and mappers over memory, JSON file, SQLite and MongoDB; file storage in memory or on the filesystem |
| Infrastructure | configuration, security (HS256/RS256), tenant guard, language, logging, metrics, housekeeping worker |
| Presentation | OData v4 engine, REST, auth, health, web console (Diet, tabler.io, htmx), Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | event-mesh-srv (binary buildpack), event-mesh-approuter (Node.js), XSUAA, user-provided config | MongoDB service |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret, PersistentVolumeClaim | SQLite volume, or MongoDB for several replicas |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | id, plan, status, quotas | owns all other entities (tenantId) |
| BrokerService | name, status, class, region, limits | 1 : n queues, topics, subscriptions, applications |
| EventQueue | limits, redeliveries, time to live | 0..1 dead message queue |
| Topic | topicString, status | 0..1 EventSchema |
| EventSubscription | topicFilter, selector | n : 0..1 queue, topic, application |
| EventMessage | payload, status, priority, publicationId | one copy per queue or subscription |
| EventSchema | name, version, format, content, status | 1 : n topics |
| EventApplication | type, permitted topics | n : 1 broker |
| MeshBridge | forwarded topics, max. hops | source and target broker |
| StoredFile | name, folder, size, SHA-256, uploader | 0..1 broker |
| UserAccount, Role | roles, scopes, language, lock state | n : m |
| LogEntry | category, severity, event, actor | |

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | One OData engine behind REST, OData and CLI | identical validation and authorization in every channel |
| AD-2 | One copy of a message per queue or subscription | each consumer has its own state; every outcome stays visible |
| AD-3 | Refused messages are kept with their reason | publishers and operators see why nothing arrived |
| AD-4 | Consumers pull; no webhooks, no outbound connections | no server-side request forgery through stored addresses |
| AD-5 | Reasons are stored as key and arguments | the same message reads in English and German |
| AD-6 | Built-in JWT login plus XSUAA | runs on its own and behind the SAP BTP approuter |
| AD-7 | Tenant registry in the provider tenant, plans with quotas | multi tenancy without a separate admin service |
| AD-8 | dmd as the build compiler | uim-framework `~main` fails with ldc2 |
| AD-9 | Server-rendered console next to the Fiori app | operation without a Node build or approuter; same ports and rights |
| AD-10 | Files on the filesystem behind a port, not in the database | large content stays out of the documents; other stores can be added as adapters |
| AD-11 | The console reads rights from the roles on every request | a revoked role or a locked user takes effect at once, not when the token expires |
