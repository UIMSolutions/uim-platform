# UIM Alert Notification Service

A service for **routing alert events to the people and tools that need them**, in the style of *SAP Alert
Notification service for SAP BTP*. Applications, pipelines and monitors **send events**. **Subscriptions** match
them with **conditions** and deliver them through **actions**: e-mail, Slack, Microsoft Teams, webhooks,
ServiceNow, PagerDuty, Jira, or the **event store**, from which consumers pull them. Failed deliveries are retried
with exponential back-off. After the last attempt, the event goes to a **fallback action**. The service has a
built-in login (JWT) with users and roles, an audit log, and a UI in English and German.

The channels are simulated. No mail is sent and no URL is called. Hosts in the reserved `.invalid` domain
(RFC 2606) fail, and every other destination succeeds. So retries, fallbacks and undelivered events can be shown
and tested without external systems. The channel port (`IDeliveryChannel`) is where a real HTTP or SMTP client
would plug in.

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
| **Event** | Something that happened. It has an **event type** (`DeploymentFailed`), a **category** (`notification`, `alert`, `exception`), a **severity** (`info` < `notice` < `warning` < `error` < `fatal`), a subject and body, the affected **resource** (name, type, instance), a **region**, up to 20 **tags** (`env=prod`) and the event time. Events cannot be changed after they are sent. Each event gets a computed routing **status**: `unmatched`, `pending`, `delivered`, `partial` or `undelivered`. |
| **Condition** | Compares one **property** of an event (or one tag) with a value. The predicates are `equals`, `notEquals`, `contains`, `notContains`, `startsWith`, `endsWith`, `lessThan`, `greaterThan`, `exists` and `notExists`. A condition can be **mandatory**. |
| **Action** | One delivery channel with its **destination**: e-mail addresses (at most 50), or a URL for webhook, Slack, Teams, ServiceNow, PagerDuty and Jira. `store` needs no destination. An action can be `enabled` or `disabled` and can name a **fallback action**. |
| **Subscription** | Combines conditions with actions. It can be `enabled` or `disabled`, and can be **snoozed** for up to 30 days. |
| **Delivery** | One event through one action. Its status is `pending`, `delivered` or `failed`. A delivery records the attempts, the next attempt, the message of the channel, and whether it went through a fallback (`viaFallback`) or was a test. Deliveries of `store` actions are the **stored events**. |

### Matching (SAP Alert Notification semantics)

* Every **mandatory** condition must match.
* The other conditions are **grouped by property**, with tags grouped by their key. Within a group, conditions are
  alternatives (*or*); across groups, all must match (*and*). Example: `eventType = DeploymentFailed`,
  `eventType = AppCrashed` and `region starts with eu` match both event types, but only in Europe.
* Text comparisons ignore case. `lessThan` and `greaterThan` compare numbers numerically, severities by rank, and
  other texts lexically.
* Only enabled, unsnoozed subscriptions match. Each enabled action of the matching subscriptions gets **one**
  delivery per event, even if several subscriptions share the action.

### Delivery, retries and fallback

1. When an event is sent, it is matched and every delivery is attempted at once.
2. A failed attempt is retried after `retryDelaySeconds · 2^(n-1)`, capped at one day, up to
   `maxDeliveryAttempts` attempts in total (default 3). The housekeeping runs the retries when they are due.
3. When the last attempt fails, the delivery becomes `failed` (undelivered). If the action has a fallback action, the
   event is delivered once more through it, one level deep.
4. An operator can **retry** a failed delivery once the channel works again, or send a **test** notification
   through an action. A test is a single attempt and is not counted in the KPIs.

### Business rules (enforced by the use cases, not by the adapters)

* Names of conditions, actions and subscriptions are unique per tenant, ignoring case.
* A condition or action that a subscription uses cannot be deleted. Neither can an action that is the fallback of
  another action.
* An action cannot be its own fallback, and a fallback cannot have a fallback itself.
* A disabled action cannot send a test.
* A snooze lasts at most 30 days. Snoozing for 0 minutes resumes the subscription.
* Event types are letters, digits, `.`, `_` and `-`. The event time may be at most one hour in the future. Tags
  are `key=value` pairs.
* Events cannot be updated. Deleting an event (Configure) removes its deliveries as well.
* Only failed deliveries can be retried.
* Demo content needs a tenant without conditions, actions and subscriptions.
* Identity: you cannot lock or delete your own account. The last administrator cannot be removed, and the scopes of
  the built-in roles are protected.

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
| `Read` | Read conditions, actions, subscriptions, events, deliveries and the KPIs; preview the routing of an event |
| `Produce` | Send events (producer applications, CI/CD pipelines, monitors) |
| `Operate` | Enable, disable and snooze subscriptions and actions; send test notifications; retry deliveries. Includes `Produce` |
| `Configure` | Maintain conditions, actions and subscriptions; delete events; housekeeping and demo content. Includes `Operate` |
| `Admin` | Users, roles, the audit log |

Every scope includes Read. Configure includes Operate, and Operate includes Produce.

| Built-in role (= XSUAA role template) | Scopes | Role collection on BTP |
|---|---|---|
| `Viewer` (default for new users) | Read | `AlertNotificationViewer` |
| `EventProducer` | Read, Produce | `AlertNotificationProducer` |
| `AlertOperator` | Read, Produce, Operate | `AlertNotificationOperator` |
| `AlertManager` | Read, Produce, Operate, Configure | `AlertNotificationManager` |
| `Administrator` | all (cannot be changed) | `AlertNotificationAdministrator` |

On BTP, technical producers get a client-credentials token. [xs-security.json](approuter/xs-security.json) grants
the `Read` and `Produce` authorities to them.

### Login flow (`jwt` mode)

1. On the first start, `admin` is created. Its password comes from `adminPassword`; if that is empty, a generated
   password is logged **once**.
2. `POST /auth/login {username, password, tenant?}` returns `{access_token, token_type, expires_in, scope, user}`.
3. Every REST and OData call then sends `Authorization: Bearer <token>`. Without a token the answer is `401`; without
   the needed scope it is `403`.
4. Passwords are stored as PBKDF2-HMAC-SHA256 hashes (120 000 iterations, salted, compared in constant time). After
   `maxFailedLogins` failed attempts the account is locked for `lockSeconds`.
5. `GET /auth/me`, `PATCH /auth/me` (own profile), `POST /auth/password` (own password), `POST /auth/logout`.

In the Fiori app, the login dialog appears before any data is loaded. Buttons are shown only to users who have the
scope for them.

### Audit log

Every change is written to the structured log and to the persistent audit log: logins, users and roles, every create,
update and delete, state changes, snoozes, sent events, failed and fallback deliveries, retries, tests, purges and
housekeeping. Each entry has a category (`security`, `administration`, `configuration`, `routing`, `system`) and a
severity. Passwords are never logged.

---

## Internationalization (English, German)

* **UI**: [frontend/i18n/i18n.properties](frontend/i18n/i18n.properties) (English) and
  [i18n_de.properties](frontend/i18n/i18n_de.properties) (German) have the same keys. Every enum value is translated
  (`enum_*`). The language comes from the user's profile, the EN/DE switch in the shell bar, or the browser.
* **Backend messages**:
  [domain/exceptions/messages.d](backend/source/uim/platform/alert_notification/domain/exceptions/messages.d) holds
  every business message in English and German, and a unit test checks that both catalogs have the same keys. Each
  request is answered in the language of its `Accept-Language` header or `sap-language` parameter. The CLI takes
  `--lang=de` or follows `LANG`.

---

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | In the process | Tests and throw-away demos |
| `file` | One JSON snapshot (`dataFile`), written once per batch | Development; shared by server, CLI and GUI |
| `sqlite` / `database` | One SQLite file (`databaseFile`), WAL, one transaction per batch | Single node, larger data |
| `mongodb` | A MongoDB database (`mongoUri`, `mongoDatabase`), collections `ans.*` | Several instances, Kubernetes, SAP BTP |

A bound MongoDB service in `VCAP_SERVICES` takes precedence over `mongoUri`.

---

## Project layout

```
alert-notification/
├─ mta.yaml                     SAP BTP deployment (backend, approuter, XSUAA, MongoDB, config service)
├─ backend/
│  ├─ dub.sdl                   configurations defaultRun (server), cli, gui, defaultTest
│  ├─ config/default.json       defaults (overridden by ALERT_NOTIFICATION_* env and VCAP_SERVICES)
│  ├─ source/app.d · cli.d · gui.d
│  ├─ source/uim/platform/alert_notification/
│  │  ├─ domain/                entities (condition, action, subscription, event, delivery, user, role, log entry),
│  │  │                         types (ids, names, tags, scopes), enumerations, exceptions + EN/DE catalog,
│  │  │                         services (matching, routing, delivery status network, roles)
│  │  ├─ ports/                 use cases, repositories, storages (unit of work), gateways (delivery channel),
│  │  │                         messaging, services
│  │  ├─ application/           DTOs, use cases (configuration, events, deliveries, access, housekeeping),
│  │  │                         services (delivery dispatcher, statistics, capabilities, demo data, support)
│  │  ├─ persistence/           repositories, storages (memory, file, SQLite, MongoDB), mappers, records
│  │  ├─ infrastructure/        configuration, security (JWT, PBKDF2), clients (simulated delivery channel),
│  │  │                         i18n, logging, monitoring, workers (housekeeping), container
│  │  └─ presentation/          odata (EDM model, engine), http (REST, auth, health), web (/app), cli, gui
│  └─ tests/alert_notification_flows.d   end-to-end flows on every storage
├─ frontend/                    Fiori 3 app: view/, controller/, fragment/, model/, i18n/, localService/, test/
├─ approuter/                   xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
└─ k8s/                         configmap, deployment, service, secret.example
```

The Fiori app has five pages:

* *Overview*: the KPIs, the latest events, the deliveries that need attention, *Send Event*, demo content and
  housekeeping. Every KPI tile leads to its list.
* *Events*: events with filters for severity (including *error or fatal*), category and status. You can send an
  event and preview its routing first, send a copy of an event again, see its details and deliveries, or delete it.
* *Routing*: subscriptions (enable or disable, snooze or resume, their deliveries), conditions (with a live
  preview of the expression) and actions (enable or disable, send a test, their deliveries).
* *Deliveries*: all deliveries, the stored events and the undelivered ones, optionally limited to one event,
  subscription or action. Failed deliveries can be retried.
* *Administration*: users, roles and the audit log.

> The folders `source/`, `tests/`, `views/`, `build/` and the files `dub.sdl`, `dub.selections.json`, `Dockerfile`
> and `Containerfile` at the root of `alert-notification/` are the previous, single-module version of the service.
> They are no longer built and can be removed.

---

## Build and run

You need dmd 2.11x or ldc2 1.40+, dub, and libsqlite3 (`libsqlite3-dev`).

### Local development

```bash
cd alert-notification/backend
dub build                                   # → build/uim-alert-notification-platform-service
./build/uim-alert-notification-platform-service
# config/default.json: port 8131, storage file (data/alert-notification.json), authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8131/app/index.html   (sign in as admin; "Create demo content")
# OData:     http://localhost:8131/odata/v4/alert-notification/$metadata
# REST:      http://localhost:8131/api/v1/alert-notification/capabilities
# Health:    http://localhost:8131/health

# without login (development only), in SQLite
ALERT_NOTIFICATION_AUTH_MODE=open ALERT_NOTIFICATION_STORAGE=sqlite ./build/uim-alert-notification-platform-service

# MongoDB
ALERT_NOTIFICATION_STORAGE=mongodb ALERT_NOTIFICATION_MONGO_URI=mongodb://localhost:27017 \
  ./build/uim-alert-notification-platform-service
```

The demo content:

* **Conditions**: seven. Two compare severities (`severity > warning`, `severity > info`), and three compare event
  types (`DeploymentFailed`, `AppCrashed`, `security.*`). One matches European regions, and one is a mandatory
  condition on the tag `env = prod`.
* **Actions**: six, all of them simulated.
  * The event store, operations e-mail, Slack #ops-alerts and PagerDuty.
  * A legacy webhook on `monitoring.legacy.invalid`. It always fails and falls back to the operations e-mail.
  * A disabled Teams channel.
* **Subscriptions**: four. *Critical production alerts*, *Deployments in Europe*, *Keep every warning*, and
  *Security events*, which is snoozed for two hours.
* **Events**: six, routed at once. One of them matches no subscription, and the webhook deliveries are waiting for
  their retry.
* **Test**: one test notification through Slack.

### CLI

```bash
dub build --config=cli
./build/uim-alert-notification-cli help
./build/uim-alert-notification-cli seed
./build/uim-alert-notification-cli preview DeploymentFailed "Deployment failed" --severity=error \
  --region=eu10 --tags=env=prod                               # where would it go? nothing is sent
./build/uim-alert-notification-cli send DeploymentFailed "Deployment failed" --severity=error \
  --region=eu10 --tags=env=prod
./build/uim-alert-notification-cli deliveries --status=pending
./build/uim-alert-notification-cli housekeeping               # runs due retries, ends snoozes
./build/uim-alert-notification-cli undelivered
./build/uim-alert-notification-cli retry <delivery>
./build/uim-alert-notification-cli snooze prod-critical 60
./build/uim-alert-notification-cli action-state teams-dev enabled
./build/uim-alert-notification-cli test-action ops-slack
./build/uim-alert-notification-cli stored-events
./build/uim-alert-notification-cli test-action teams-dev --lang=de   # rejected: disabled (German message)
./build/uim-alert-notification-cli list Events --filter="severity eq 'fatal'"   # generic entity commands
```

The CLI and the GUI (`dub build --config=gui`, GtkD 3) use the same container and storage as the server. With the
`file` and `sqlite` storages they share data with a running server.

### Container / Kubernetes / SAP BTP

```bash
# from alert-notification/
docker build -f backend/Dockerfile -t uim-platform/alert-notification .
docker run -p 8131:8131 -e ALERT_NOTIFICATION_JWT_SECRET=$(openssl rand -base64 48) \
  -e ALERT_NOTIFICATION_ADMIN_PASSWORD='change me now' -v alert-notification-data:/data uim-platform/alert-notification

cp k8s/secret.example.yaml k8s/secret.yaml   # fill in, never commit
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-alert-notification_2.0.0.mtar
```

On SAP BTP, the XSUAA binding switches the service to `xsuaa` mode. Assign the role collections listed under
[Scopes and roles](#scopes-and-roles).

---

## APIs

### OData v4 — `/odata/v4/alert-notification`

* **Entity sets**: `Conditions`, `Actions`, `Subscriptions`, `Events` (create and delete only), `Deliveries` (read
  only), `Users`, `Roles`, `LogEntries` (read only), and the singleton `Statistics`.
* **Query options**: `$filter` (including `in`, `contains`, `and` and `or`), `$orderby`, `$top`, `$skip`, `$count`,
  `$search` and `$select`. `$batch` is supported. `$metadata` includes Fiori UI annotations.
* **Computed values**: the expression of a condition; the names of referenced objects; the use counts; whether a
  subscription is active and until when it is snoozed; the routing status and delivery counts of an event;
  whether a delivery is a stored event.
* **Lists**: tags and labels are `Collection(Edm.String)`.

Unbound actions:

* Routing: `SetActionState` and `SetSubscriptionState` (`id`, `state`), `TestAction`, `SnoozeSubscription` (`id`,
  `minutes`; 0 resumes), `RetryDelivery`.
* Producers: `PreviewRouting`, which takes the members of an event and returns the subscriptions and actions it would
  reach, without sending.
* Operations: `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`.

### REST — `/api/v1/alert-notification`

| Method | Path | |
|---|---|---|
| GET | `/<resource>[?$filter=…&$orderby=…&$top=…]` | `{count, resources}` |
| GET / POST / PUT / PATCH / DELETE | `/<resource>[/{id}]` | Resources: `conditions`, `actions`, `subscriptions`, `events` (POST, GET, DELETE), `deliveries` (read), `users`, `roles`, `logs` (read) |
| POST | `/events` | Producer API. Also accepts the SAP format: `affectedResource {resourceName, resourceType, resourceInstance}`, `tags` as an object, and `eventTimestamp` in Unix seconds |
| POST | `/events/preview` | The routing of an event, without sending it |
| POST | `/actions/{id}/state {state}` · `/actions/{id}/test` | |
| POST | `/subscriptions/{id}/state {state}` · `/subscriptions/{id}/snooze {minutes}` | |
| POST | `/deliveries/{id}/retry` · `/users/{id}/unlock` | |
| GET | `/events/{id}/deliveries`, `/actions/{id}/deliveries`, `/subscriptions/{id}/deliveries` | Children |
| GET | `/matched-events` · `/undelivered-events` | Consumer API: the stored events, and the deliveries that failed for good |
| POST | `/housekeeping` · `/logs/purge` · `/demo-data` | |
| GET | `/statistics` · `/capabilities` · `/meta` | |

Errors have the form `{"error": {code, message, requestId, target}}` with the status 400, 401, 403, 404, 409, 413,
422 or 500. The message is in the caller's language.

### Auth and health

`GET /auth/config` (public), `POST /auth/login`, `GET|PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`, and
`GET /health` (also `/api/v1/health`, with the housekeeping metrics).

---

## Configuration

Values are applied in this order, each overriding the one before:

1. Built-in defaults.
2. `config/default.json`.
3. `config/<UIM_PROFILE>.json`.
4. `ALERT_NOTIFICATION_<KEY>` environment variables.
5. `VCAP_SERVICES`: the user-provided service `alert-notification-config`, and the `mongodb` and `xsuaa` bindings.
6. CLI options.

| Key (env) | Default | |
|---|---|---|
| `port` (`ALERT_NOTIFICATION_PORT`) | 8131 | |
| `storage` | `file` | `memory` \| `file` \| `sqlite` (`database`) \| `mongodb` |
| `dataFile` / `databaseFile` | `data/alert-notification.json` / `.db` | |
| `mongoUri` / `mongoDatabase` | `mongodb://127.0.0.1:27017` / `uim_alert_notification` | |
| `authMode` | `jwt` | `open` \| `jwt` (XSUAA is detected) |
| `jwtSecret` (`ALERT_NOTIFICATION_JWT_SECRET`) | – | ≥ 32 characters; if empty, a random secret is used and tokens end with the process |
| `tokenTtlSeconds` | 3600 | |
| `adminUser` / `adminPassword` | `admin` / – | The first administrator |
| `passwordIterations`, `maxFailedLogins`, `lockSeconds`, `minPasswordLength` | 120000, 5, 900, 10 | |
| `maxRequestBytes` | 1 MiB | |
| `maxDeliveryAttempts` | 3 | Attempts per delivery before it fails (and goes to the fallback) |
| `retryDelaySeconds` | 60 | Delay before the first retry; it doubles with every further attempt (at most one day) |
| `eventRetentionDays` | 7 | Older events are removed with their deliveries |
| `logRetentionDays` | 30 | Audit log |
| `housekeepingIntervalSeconds` | 60 | Retries, snoozes and retention; 0 = only on demand |
| `workerTenants` | `["default"]` | |
| `defaultLanguage` | `en` | `en` \| `de` |
| `frontendDir` | `../frontend` | `""` on BTP (the approuter serves the app) |

`uim-alert-notification-cli config` shows the effective configuration, with secrets masked.

---

## Tests

```bash
cd alert-notification/backend
dub test        # unit tests of every module + tests/alert_notification_flows.d (memory, file, SQLite)
ALERT_NOTIFICATION_TEST_MONGO_URI=mongodb://localhost:27017 dub test     # also MongoDB
# frontend (served by the backend):
#   http://localhost:8131/app/test/unit/unitTests.qunit.html
#   http://localhost:8131/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

## License

Apache 2.0 — © 2018-2026 Ozan Nurettin Süel (UI-Manufaktur UG *R.I.P*)
