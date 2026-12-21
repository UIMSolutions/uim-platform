# Advanced Event Mesh Service

Event brokers with queues, topics, subscriptions, schemas and mesh bridges, part of the UIM platform and modelled on SAP Integration Suite, Advanced Event Mesh. Applications publish messages to topics; consumers receive them from queues and acknowledge them.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Web console** (`/ui`): tabler.io and htmx, rendered by the backend (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
advanced-events/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by EVENT_MESH_* variables and VCAP_SERVICES)
│   ├── views/               Diet templates of the web console
│   ├── docs/messaging.md    delivery rules in detail
│   ├── source/uim/platform/event_mesh/
│   │   ├── domain/          entities, value types, enumerations, topic, selector and schema rules, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, gateways)
│   │   ├── application/     use cases, application services, DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB), file storage
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), tenancy, i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, web console, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows on memory, file and SQLite storage
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
├── k8s/                     Kubernetes manifests
└── source/, dub.sdl, …      the previous version, kept for reference
```

## Features

- **Broker services** with status, class, cloud provider, region and limits. Only running or degraded brokers accept and deliver messages.
- **Queues** with ingress and egress switches, spool and size limits, redelivery limit, time to live and a dead message queue.
- **Topics and subscriptions**: topic filters use `*` for one level and `>` for all further levels. Selectors such as `priority = 'urgent'` narrow a subscription. A subscription feeds a queue or keeps its messages itself.
- **Messages**: publish to a topic or a queue, receive, acknowledge, reject. The rules are in [backend/docs/messaging.md](backend/docs/messaging.md).
- **Event schemas**: JSON Schema, Avro and others, with the lifecycle draft → active → deprecated → retired. A topic with a schema checks its payloads.
- **Applications** may be limited to the topics they publish and subscribe to.
- **Mesh bridges** forward matching messages to another broker of the same tenant, over any number of hops. Rings are safe.
- **Header**: central search over the mesh and its messages, and for administrators also users, roles and tenants. Notifications report brokers that are down, queues filling up, dead messages, quotas, locked users, failed logins and changes. The help dialog opens on the topic of the current page.
- **User menu**: profile, settings (theme, density, start page, notification polling), language (en/de), password change and sign-out.
- **Identity and access**: built-in login (HS256 JWT, PBKDF2 passwords, lockout after failed attempts) or XSUAA (RS256) behind the approuter. User and role management, plus an audit log.

  | Scope | Allows | Built-in role |
  |---|---|---|
  | Read | read the mesh, its messages and the key figures | Viewer |
  | Publish | publish, receive, acknowledge and reject (includes Read) | Publisher |
  | Manage | create, change and delete mesh objects, purge queues, housekeeping (includes Publish) | Operator |
  | Admin | users, roles, audit log and tenants | Administrator |
- **Multi tenancy**: every tenant has its own brokers, messages, users and roles. The provider tenant onboards tenants (with built-in roles and a first administrator), suspends them (no login, no access) and offboards them (all data is removed). Tenants can override the limits of their plan:

  | Plan | Brokers | Queues | Messages per day | Users |
  |---|---|---|---|---|
  | free | 1 | 10 | 1,000 | 5 |
  | standard | 5 | 500 | 100,000 | 100 |
  | enterprise | unlimited | unlimited | unlimited | unlimited |

## Web console (`/ui`)

A server-rendered console for operating the mesh. It needs no Node build and runs next to the Fiori app; without a Fiori app, `/` opens it.

- **Left sidebar**: the navigation, limited to what the user may do. It collapses to icons.
- **Right sidebar**: the user, their roles and rights, notifications (refreshed every 60 s) and help for the page. It can be closed.
- Both states are remembered in the browser. Shortcuts: `Alt+[` and `Alt+]`. On small screens the right sidebar starts closed.
- **Pages**: dashboard, brokers, queues (receive, purge), topics and subscriptions, messages (filter, acknowledge, reject, delete), publish, file storage. Administrators also get users, roles, the rights matrix and the audit log.
- **Not in the console**: creating and changing brokers, queues, topics, subscriptions, schemas, applications, bridges and tenants. Use the Fiori app or the API.
- **Rights**: click a cell of the rights matrix to grant or revoke a right. In the console, changed roles and locked users take effect on the next request. REST and OData calls use the scopes in the token, so there a change applies when the token expires (`tokenTtlSeconds`).
- **Security**: the login keeps the token in an HttpOnly, SameSite=Strict cookie, and every POST needs a CSRF token. Behind the approuter the `Authorization` header is used instead.
- The browser loads tabler.io, its icons and htmx from cdn.jsdelivr.net (pinned versions).

## File storage

Schemas, AsyncAPI documents, sample payloads and documentation, per tenant. A file can be put in a folder and linked to a broker.

- Read may list and download. Manage may upload and delete own files. Admin may delete any file.
- Uploads, downloads and deletes are in the audit log. Offboarding a tenant removes its files.
- With `storage=memory` files are kept in memory. Otherwise they are on disk under `fileStorageDir/<tenant>/`, as `<id>.bin` plus `<id>.json` with the metadata and SHA-256. This also applies to `sqlite` and `mongodb`.
- Several instances need a shared volume for `fileStorageDir`. On Cloud Foundry the container disk is lost on every restart, so mount a volume service there.

## Limits to know about

- The brokers are simulated inside this service. It speaks REST and OData, not SMF, AMQP or MQTT, and opens no connections to other systems.
- These attributes are therefore stored but have no effect: broker, application and bridge addresses, webhook URLs, connection and consumer limits, queue access type and permission, bridge TLS, compression, retries and queue bindings.
- Consumers pull. There is no push delivery.
- Payloads may have up to 30 MB. MongoDB stores at most 16 MB per document, so keep them below that with `storage=mongodb`.
- Several instances need MongoDB as shared storage. SQLite and the JSON file have one writer.

## Build and run

uim-framework `~main` currently builds with **dmd** only (ldc2 fails).

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

EVENT_MESH_JWT_SECRET=$(openssl rand -base64 48) EVENT_MESH_ADMIN_PASSWORD='change me now' \
  ./build/uim-event-mesh-platform-service
# Fiori app: http://localhost:8108/app/index.html  (user admin)
# Console:   http://localhost:8108/ui
```

Without `EVENT_MESH_ADMIN_PASSWORD` the first start generates a password and writes it to the log. With `EVENT_MESH_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-event-mesh-cli seed --storage=sqlite            # demo content in an empty tenant
./build/uim-event-mesh-cli publish orders/eu/created '{"orderId":"1","customer":"c","amount":2}' --broker=eu-prod --storage=sqlite
./build/uim-event-mesh-cli receive eu-billing --ack --storage=sqlite
./build/uim-event-mesh-cli help
```

### Tests

| What | How |
|---|---|
| Backend | `dub test --compiler=dmd`; set `EVENT_MESH_TEST_MONGO_URI` to include MongoDB |
| Frontend units | open `/app/test/unit/unitTests.qunit.html` |
| Frontend journey (OPA5) | open `/app/test/integration/opaTests.qunit.html` with the server in open mode and the demo content; it consumes one message |

## API

REST under `/api/v1/event-mesh`. Every call goes through the OData engine, so validation and authorization are the same in all channels.

| Method | Path | |
|---|---|---|
| GET, POST, PUT, PATCH, DELETE | `/broker-services`, `/queues`, `/topics`, `/subscriptions`, `/schemas`, `/applications`, `/bridges`, `/tenants`, `/users`, `/roles` | `$filter`, `$orderby`, `$top`, `$skip`, `$search` |
| GET, DELETE | `/messages` | |
| GET | `/logs` | audit log |
| POST | `/messages` or `/messages/publish` | `{brokerServiceId, topicString or queueId, payload, …}` |
| POST | `/queues/{id}/receive`, `/subscriptions/{id}/receive` | the next message, 204 if there is none |
| POST | `/messages/{id}/acknowledge`, `/messages/{id}/reject` | |
| POST | `/queues/{id}/purge`, `/housekeeping`, `/demo-data`, `/users/{id}/unlock`, `/logs/purge` | |
| GET | `/broker-services/{id}/queues`, `…/topics`, `…/subscriptions`, `…/applications`, `/queues/{id}/messages`, `/topics/{id}/subscriptions` | |
| GET, POST | `/files` | list (`?folder=`); upload: the body is the file, `?fileName=&folder=&brokerServiceId=&description=` |
| GET, DELETE | `/files/{id}`, GET `/files/{id}/content` | metadata, delete, download |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta` | |

OData v4 lives under `/odata/v4/event-mesh`: BrokerServices, Queues, Topics, Subscriptions, EventMessages, EventSchemas, EventApplications, MeshBridges, Tenants, Users, Roles, LogEntries and the singleton Statistics. Actions: PublishMessage, ReceiveMessage (404 if the queue is empty), AcknowledgeMessage, RejectMessage, PurgeQueue, RunHousekeeping, SeedDemoData, UnlockUser, PurgeLogs.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language comes from `Accept-Language`, the tenant from the token.

**Changed since version 1**: a bearer token is required, and the tenant comes from it. The `/by-tenant/{tenantId}` paths are gone because they allowed reading other tenants.

## Configuration

Later sources win: `backend/config/default.json`, then environment variables (`EVENT_MESH_` plus the key in upper case, e.g. `EVENT_MESH_DEFAULT_LANGUAGE`), then `VCAP_SERVICES` (user-provided service `event-mesh-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8108 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | open, jwt (built-in login), xsuaa |
| jwtSecret, adminUser, adminPassword | | token secret (≥ 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| messageRetentionDays, logRetentionDays | 7, 30 | housekeeping |
| ackTimeoutSeconds | 300 | unacknowledged messages return to their queue |
| housekeepingIntervalSeconds | 60 | 0 turns the worker off |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| webConsole | true | the console under `/ui` |
| fileStorageDir, maxFileBytes | data/files, 16777216 | root of the file storage, largest file (at most 16 MB) |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-event-mesh_2.0.0.mtar`. Each token's zone id (`zid`) is the tenant, so set `defaultTenant` in the service `event-mesh-config` to the zone id of the provider subaccount. The XSUAA instance uses `tenant-mode: dedicated`; subscribing further subaccounts needs a SaaS registry with onboarding callbacks, which is not part of this service. For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` there.
- **Containers**: `docker build -f backend/Dockerfile -t uim-platform/event-mesh .` (Podman: `backend/Containerfile`). The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml` and fill it in. Then apply `configmap.yaml`, `secret.yaml`, `pvc.yaml`, `deployment.yaml` and `service.yaml` in `k8s/`. Do not apply the whole directory: that would also apply the example secret.

## License

Apache 2.0, see [LICENSE](../LICENSE).
