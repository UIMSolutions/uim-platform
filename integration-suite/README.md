# Integration Suite Service

A multi-tenant integration service for the UIM platform, modelled on SAP Integration Suite. It covers cloud
integration (packages, flows, message mappings), a message monitor, API management, an event mesh and B2B trading
partners. People work with it in an SAP Fiori 3 / OpenUI5 interface (English and German); applications use the
OData V4 and REST APIs.

## Features

- **Cloud integration (design time):**
  - Integration packages group flows and mappings (draft → released → deprecated).
  - An integration flow has a sender (adapter and endpoint), an optional message mapping, steps, a timeout and a
    receiver. Adapters: HTTP, SOAP, REST, OData, IDoc, SFTP, JDBC, JMS, AMQP, Kafka, Mail, AS2, SuccessFactors,
    Ariba and ProcessDirect.
  - A message mapping converts a source to a target format (EDIFACT, X12, IDoc, XML, JSON, CSV, fixed length, HL7)
    with one rule per line.
- **Runtime:**
  - Deploying starts a flow with its current version. A flow in a deprecated package or without sender or receiver
    endpoint is refused; a missing or inactive mapping ends in the runtime status `error`, with the reason.
  - Changes after a deployment are flagged as undeployed changes until the next deployment.
  - Messages to a started flow are processed by a simulated runtime and logged: status, sender, receiver,
    correlation id, size, duration and attempt.
  - Failed messages keep their payload until they are retried (a new attempt) or cancelled. The test markers
    `simulate-error` (HTTP 500) and `simulate-timeout` (fails on the first attempt only) make failures reproducible.
- **API management:** API proxies (base path, target endpoint, policies; draft → published → deprecated → retired)
  and API products that bundle published proxies with environments, OAuth scopes and a quota per minute.
- **Event mesh:**
  - Events are published to topics such as `sales/order/created`.
  - Topic subscriptions route them into queues. `*` matches one level and `>` matches the rest.
  - Queues have a capacity, a maximum event size, a retention and an optional dead message queue. Suspended queues
    and inactive subscriptions receive nothing. Queues can be purged.
- **B2B:** trading partners (customer, supplier, logistics provider, bank, subsidiary) with message standard,
  identifier scheme, identifier, country, contact and agreements.
- **Webhooks:**
  - Events: `flow.deployed`, `flow.undeployed`, `flow.deploymentFailed`, `message.failed`, `message.completed`,
    `package.released`, `api.published`, `api.retired` and `queue.full`.
  - Three failed deliveries in a row mark a webhook as failing.
  - Deliveries are simulated unless `allowOutboundHttp` is set.
- **Service accounts:** technical clients authenticate with client credentials at `/auth/token`. The secret is
  shown once and can be rotated.
- **Login and access:**
  - Built-in login with users, roles and lockout. Users change their password and edit their profile.
  - Scopes build on each other: `Read` ⊂ `Operate` ⊂ `Develop` ⊂ `Configure`, plus `Admin`.
  - Built-in roles: Viewer, Operator, IntegrationDeveloper, IntegrationManager and Administrator.
  - On SAP BTP, XSUAA is used instead.
- **Multi tenancy:**
  - Every tenant has its own integration content, messages, APIs, queues, partners, webhooks, accounts, users
    and roles. The tenant comes from the token (`zid`).
  - The provider tenant keeps the tenant registry: onboarding (built-in roles and the tenant's administrator),
    plans, suspension and offboarding.
  - Plans set quotas, which individual limits override:

    | Plan | Integration flows | Messages per day | API proxies |
    |---|---|---|---|
    | free | 10 | 1,000 | 5 |
    | standard | 200 | 100,000 | 100 |
    | enterprise | unlimited | unlimited | unlimited |

- **Operations:**
  - Audit log.
  - Notifications: failed messages, failed deployments, undeployed changes, full queues, failing webhooks,
    expiring accounts, quotas, suspended tenants, locked users, failed logins and changes of others.
  - Central search, statistics, housekeeping (audit log, old messages, expired events) and demo content.
- **Web console** (`/ui`, tabler.io + htmx, server-side Diet templates):
  - Collapsible left sidebar (navigation) and collapsible right sidebar (you, your roles and rights, live
    notifications, help of the page). Both states are kept in the browser; shortcuts `Alt+[` and `Alt+]`.
  - Dashboard (KPIs, recent messages, demo content), packages, integration flows (deploy, undeploy), message
    monitor (filter, send test message, retry, cancel), API management, event mesh (publish, purge), trading
    partners and the file storage.
  - Role and right management: users (roles, lock, unlock), roles (rights, members) and a rights matrix that grants
    or revokes a right with one click. Every page and action checks the caller's scopes.
  - English and German (language menu; stored in a cookie and the user's profile).
- **File storage:** integration artifacts (WSDL, XSD, certificates, sample payloads …) per tenant, in virtual
  folders and optionally assigned to an integration package. Upload needs Develop; the uploader or Configure may
  delete; downloads and changes are audited. In memory with storage `memory`, otherwise on the filesystem
  (`fileStorageDir`). Offboarding a tenant removes its files.
- **Languages:** English and German, for business messages and both UIs.
- **Storage:** memory, a JSON file, SQLite or MongoDB.

## Architecture

```
integration-suite/
├── mta.yaml                 SAP BTP / Cloud Foundry: backend, approuter, XSUAA, MongoDB, config service
├── backend/                 D, uim-framework 26.12.2, vibe.d 0.10.7
│   ├── config/default.json  defaults (port 8140, storage, auth mode, retention)
│   ├── source/uim/platform/integration_suite/
│   │   ├── domain/          entities (IntegrationPackage, IntegrationFlow, MessageMapping, MessageLog, ApiProxy,
│   │   │                    ApiProduct, MessageQueue, TopicSubscription, TradingPartner, Webhook, ServiceAccount,
│   │   │                    TenantEntry, UserAccount, Role, LogEntry), enumerations, types (ids, scopes, names,
│   │   │                    topics), services (runtime, quotas, roles), exceptions + en/de messages
│   │   ├── ports/           repositories, storages (unit of work), gateways (http), use case and service ports
│   │   ├── application/     use cases (packages, flows, mappings, messages, APIs, queues, subscriptions, partners,
│   │   │                    webhooks, accounts, tenants, IAM, housekeeping), services (statistics, search,
│   │   │                    notifications, capabilities, demo data), DTOs
│   │   ├── persistence/     memory, file (JSON), SQLite and MongoDB repositories, mappers; file storage
│   │   │                    (memory, filesystem)
│   │   ├── infrastructure/  configuration (env, VCAP_SERVICES), security (PBKDF2, JWT, XSUAA, secrets),
│   │   │                    clients (simulated / vibe.d HTTP gateway), workers (housekeeping), monitoring
│   │   └── presentation/    odata (EDM model, engine, $metadata), http (REST, auth, downloads),
│   │                        web (tabler console: console.d, page.d, i18n.d; Fiori static files), cli, gui
│   ├── views/               Diet templates of the console (layout with both sidebars, pages, htmx partials)
│   └── tests/               flow tests over every storage
├── frontend/                OpenUI5 1.120 (Fiori 3): views, controllers, fragments, model, i18n (en, de), tests
└── approuter/               xs-app.json, xs-security.json (5 scopes, 5 role templates), default-env.json (git-ignored)
```

The OData EDM model is the single description of the entity sets and actions:
[presentation/odata/model.d](backend/source/uim/platform/integration_suite/presentation/odata/model.d). The OData
endpoint, the REST API and the CLI are all built from it, so they authorize, validate and answer the same way.

### Frontend

The UI is a ToolPage with a ShellBar and side navigation.

- **Header:**
  - Central search with suggestions.
  - Notifications, with polling and a read state per user.
  - Help on the topic of the current page.
  - User menu: profile, language (en/de), settings (theme, density, start page, polling), password and sign-out.
- **Pages:**
  - Overview: KPIs, the plan's quotas, the latest failed messages, publish event, demo content and housekeeping.
  - Design: packages (release, deprecate), integration flows (deploy, undeploy, test message) and message mappings.
  - Flow: runtime, configuration and the flow's messages.
  - Monitor: all messages with filters; retry, cancel and details (including the kept payload).
  - APIs: API proxies (lifecycle) and API products.
  - Event Mesh: queues (fill level, purge) and topic subscriptions; publish an event.
  - Trading Partners.
  - Integration: webhooks (including a test delivery) and service accounts.
  - Administration: users, roles, tenants (quota usage) and the audit log.
- **Login:** the login comes first. The OData model is created after login, so every request carries the bearer token.

## API

| | Path |
|---|---|
| OData V4 | `/odata/v4/integration-suite/` (`$metadata`; entity sets IntegrationPackages, IntegrationFlows, MessageMappings, MessageLogs, ApiProxies, ApiProducts, MessageQueues, TopicSubscriptions, TradingPartners, Webhooks, ServiceAccounts, Tenants, Users, Roles, LogEntries, Statistics) |
| REST | `/api/v1/integration-suite/<resource>` (packages, flows, mappings, messages, apis, products, queues, subscriptions, partners, webhooks, accounts, tenants, users, roles, logs) |
| Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout`, `/auth/token` (client credentials) |
| UI | `/app/index.html` (Fiori), `/ui` (tabler console) |
| Health | `/health` |

OData actions: DeployFlow, UndeployFlow, SendMessage, RetryMessage, CancelMessage, PublishEvent, PurgeQueue,
TestWebhook, RotateSecret, RunHousekeeping, UnlockUser, PurgeLogs, SeedDemoData.

REST operations:

```
POST /flows/{id}/messages  (raw body; X-Correlation-ID, X-Sender)          → the processed message   (Operate)
POST /flows/{id}/deploy · POST /flows/{id}/undeploy                                                  (Operate)
GET  /files[?folder=…] · GET /files/{id} · GET /files/{id}/content                                    (Read)
POST /files?fileName=…&folder=…&packageId=…&description=…  (raw body)     → 201 the file            (Develop)
DELETE /files/{id}                                                         uploader (Develop) or Configure
POST /messages/{id}/retry · POST /messages/{id}/cancel                                               (Operate)
POST /events {topic, payload}                                              → PublishResult           (Operate)
POST /queues/{id}/purge                                                                              (Operate)
POST /webhooks/{id}/test · POST /accounts/{id}/secret · POST /housekeeping · POST /demo-data         (Configure)
POST /users/{id}/unlock · POST /logs/purge                                                           (Admin)
GET  /packages/{id}/flows · /packages/{id}/mappings · /flows/{id}/messages · /queues/{id}/subscriptions
GET  /notifications · /search?q= · /statistics · /capabilities
```

Example: an application sends an order to a started flow with a service account.

```sh
TOKEN=$(curl -s -u "$CLIENT_ID:$SECRET" -d grant_type=client_credentials http://localhost:8140/auth/token | jq -r .access_token)
curl -H "Authorization: Bearer $TOKEN" -H 'X-Correlation-ID: PO-4711' -H 'X-Sender: shop' \
  -H 'Content-Type: application/json' --data-binary @order.json \
  http://localhost:8140/api/v1/integration-suite/flows/replicate-webshop-orders/messages
# {"id":"…","status":"completed","durationMs":39,"attempt":1,...}
```

Errors are returned as `{"error": {code, message, requestId, target}}`. The message is in the caller's language
(`Accept-Language: de`).

## Build and run

```sh
cd backend
dub build                      # server   → build/uim-integration-suite-platform-service
dub build --config=cli         # CLI      → build/uim-integration-suite-cli
dub test                       # unit and flow tests

INTEGRATION_SUITE_ADMIN_PASSWORD='Change-me-123' ./build/uim-integration-suite-platform-service
# Fiori:   http://localhost:8140/app/index.html   (user admin)
# Console: http://localhost:8140/ui               (tabler.io, same users)

./build/uim-integration-suite-cli seed
./build/uim-integration-suite-cli flows
./build/uim-integration-suite-cli deploy order-status-to-webshop
./build/uim-integration-suite-cli send replicate-webshop-orders '{"order":"4711"}' --correlation=PO-4711
./build/uim-integration-suite-cli messages --status=failed
```

For local development without a login, set `INTEGRATION_SUITE_AUTH_MODE=open`.

Frontend tests:

- QUnit: `/app/test/unit/unitTests.qunit.html`.
- OPA journey: `/app/test/integration/opaTests.qunit.html`. The backend must run in open mode with demo content.

Approuter (local):

1. Copy the credentials from `cf service-key` into `approuter/default-env.json`. That file is git-ignored.
2. Run `npm install && npm start`. The approuter listens on port 5000 and forwards to `http://localhost:8140`.

SAP BTP: `mbt build && cf deploy mta_archives/uim-integration-suite_1.0.0.mtar`.

The backend pins uim-framework 26.12.2. The current `~main` of the framework no longer provides `IdTemplate`.

## Configuration

Settings are applied in this order. Each layer overrides the ones before it.

1. `config/default.json`
2. `config/<UIM_PROFILE>.json`
3. `INTEGRATION_SUITE_<KEY>` environment variables
4. `VCAP_SERVICES`: the user-provided service `integration-suite-config`, plus a bound MongoDB
5. CLI options

| Key | Default | |
|---|---|---|
| `port` | 8140 | `PORT` on Cloud Foundry |
| `storage` | file | memory, file, sqlite, mongodb |
| `authMode` | jwt | open, jwt; an XSUAA binding always wins |
| `jwtSecret` | random per start | at least 32 characters; required with several instances |
| `adminUser` / `adminPassword` | admin / generated | created on the first start |
| `maxRequestBytes` | 25165824 | largest request body (24 MB, file uploads); a message payload is limited to 1 MB |
| `fileStorageDir` | data/files | root of the file storage (one directory per tenant); storage `memory` keeps files in memory |
| `maxFileBytes` | 16777216 | largest file of the file storage |
| `webConsole` | true | the tabler console under `/ui` |
| `allowOutboundHttp` | false | webhooks are really delivered |
| `httpTimeoutSeconds` | 30 | webhook deliveries |
| `housekeepingIntervalSeconds` | 60 | 0 = only on demand |
| `workerTenants` | ["default"] | tenants handled by the housekeeping worker |
| `messageRetentionDays` | 30 | message logs and queued events |
| `logRetentionDays` | 30 | audit log |
| `accountExpiryWarningDays` | 14 | notification before a service account expires |
| `maxFailedLogins` / `lockSeconds` | 5 / 900 | lockout |
| `frontendDir` | ../frontend | the Fiori app served under `/app` |

## License

Apache 2.0, see LICENSE.txt.

## Offline web console assets

Tabler Core 1.0.0, Tabler Icons 3.19.0 (WOFF2) and HTMX 2.0.4 are vendored under `backend/public/vendor/` and compiled into the backend. The Diet console needs no CDN or npm at runtime; licence notices are included in container/MTAR distributions. Build the actual web console from `backend/` (for containers use `docker build -f backend/Dockerfile .`). This does not make the separate Fiori frontend offline.
