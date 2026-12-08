# NAF v4 Architecture Description — UIM Alert Notification Service

This is the architecture description of the UIM Alert Notification Service, organized along the grid of the NATO
Architecture Framework v4 (NAF v4). The implementation has three parts: a D/vibe.d backend ([backend/](backend/)),
an SAP Fiori 3 / OpenUI5 frontend ([frontend/](frontend/)) and an approuter ([approuter/](approuter/)). It is deployed
with [mta.yaml](mta.yaml), the manifests in [k8s/](k8s/), or a container image. The diagrams are in [uml.md](uml.md).

| Item | Value |
|---|---|
| Architecture | UIM Alert Notification Service 2.0.0 |
| Purpose | Route alert events from producers (applications, pipelines, monitors) to the people and tools that must react. Subscriptions match events with conditions and deliver them through actions (e-mail, chat, webhooks, ticket and on-call systems, the event store). Delivery is reliable: it retries with back-off, falls back to a second action, and can be retried by hand. The service also covers a consumer pull API, identity and access management, and an audit log |
| Scope | One service for a set of tenants (data is separated by tenant id). Routing, retries and fallbacks are real; the delivery channels are simulated behind a port |
| Reference | SAP Alert Notification service for SAP BTP (events, conditions with mandatory flag and property grouping, actions, subscriptions with snooze, the event store, the producer and consumer APIs) |

## 1. Grid mapping

| NAF v4 view | Section | Content |
|---|---|---|
| C1 Capability taxonomy | 2 | Capabilities of the service |
| C2 Enterprise vision | 2 | Goals and constraints |
| C4 / L4 Processes | 3 | Producing, routing, configuring, operating, consuming, monitoring, administering |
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
Alert Notification Service
├─ C1 Event intake
│  ├─ C1.1 Producer API                 events with type, category, severity, resource, region, tags, event time;
│  │                                    the SAP payload format (affectedResource, tag object, Unix timestamps)
│  └─ C1.2 Routing preview              where an event would go, without sending it
├─ C2 Routing configuration
│  ├─ C2.1 Conditions                   ten predicates on nine properties and tags; mandatory conditions
│  ├─ C2.2 Actions                      eight channels, destinations, enable / disable, fallback action
│  └─ C2.3 Subscriptions                conditions → actions, enable / disable, snooze
├─ C3 Delivery
│  ├─ C3.1 Matching                     mandatory, property groups (or within, and across), severity ranks
│  ├─ C3.2 Dispatch                     one delivery per event and action, through the delivery channel port
│  ├─ C3.3 Reliability                  exponential back-off retries, fallback after the last attempt, manual retry
│  └─ C3.4 Test notifications           one attempt through an action, outside the KPIs
├─ C4 Consumer API                      stored events (store actions), undelivered events
├─ C5 Identity and access management    built-in login (JWT), users, roles, scopes, XSUAA integration, lockout
├─ C6 Auditing and monitoring           audit log, KPIs (delivery rate, critical events, …), health, housekeeping
└─ C7 Internationalization              English and German UI and messages
```

### C2 — Enterprise vision

| Goal | Measure |
|---|---|
| The right people learn about problems | Conditions select events by type, severity, resource, region and tags, and subscriptions send them to every channel a team uses |
| No alert is lost silently | Every attempt is recorded. Failed attempts are retried with back-off and then go to a fallback action. Undelivered events have their own list and API, and can be retried. The event status (`partial`, `undelivered`) makes gaps visible |
| No alert storm | A subscription is snoozed during maintenance and resumes on its own, and an action receives one delivery per event, however many subscriptions match |
| Confidence before go-live | A preview shows the subscriptions and actions an event would reach, and a test notification checks an action |
| Visibility | KPIs: events and critical events of the last 24 h, unmatched events, delivery rate, pending and undelivered deliveries, stored events, active and snoozed subscriptions |
| Traceability | Every configuration change, sent event, failed and fallback delivery, retry, snooze and test is in the audit log |
| Least privilege | Five scopes: Read, Produce (producers), Operate (on-call), Configure (alert managers), Admin |

Constraints:

* The service runs on SAP BTP, on Kubernetes, or standalone.
* Mail, chat and ticket systems are not called. The simulated channel decides success by the destination host, and
  a real client replaces it behind `IDeliveryChannel`.
* Events are kept for `eventRetentionDays`.

## 3. Processes (C4 / L4)

| Process | Actors | Steps |
|---|---|---|
| P1 Configure routing | Alert manager (Configure) | Define conditions, actions with destinations and fallbacks, and subscriptions that combine them; preview the routing of a sample event |
| P2 Produce an event | Producer application, pipeline (Produce) | `POST /events`; the event is matched and delivered at once; the answer carries its routing status and delivery counts |
| P3 Deliver | Dispatcher (system) | One delivery per enabled action of the matching subscriptions; attempt through the channel; on failure schedule a retry; after the last attempt deliver through the fallback action |
| P4 Operate | On-call operator (Operate) | Snooze a subscription during maintenance; disable a broken action; send a test notification; retry undelivered deliveries |
| P5 Consume | Consumer application (Read) | Pull the stored events and the undelivered events |
| P6 Monitor | Viewer (Read) | KPIs, latest events, deliveries needing attention, deliveries per event, subscription or action |
| P7 Administer | Administrator (Admin) | Users, roles and scopes; unlock accounts; review and purge the audit log |
| P8 Housekeeping | Worker (system) | Run due retries (and fallbacks), end expired snoozes, remove events beyond the retention with their deliveries, purge old audit log entries |

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Consumers | Functions |
|---|---|---|---|
| S1 OData v4 | `/odata/v4/alert-notification` ($metadata with UI annotations, $batch) | Fiori app, integration tools | 8 entity sets, the Statistics singleton, 10 unbound actions (`SetActionState`, `TestAction`, `SetSubscriptionState`, `SnoozeSubscription`, `RetryDelivery`, `PreviewRouting`, …) |
| S2 REST | `/api/v1/alert-notification` | Producers, consumers, scripts, CI/CD | Resources; producer API `POST /events` and `/events/preview`; consumer API `/matched-events` and `/undelivered-events`; `/state`, `/test`, `/snooze`, `/retry` sub-resources; deliveries per event, action and subscription |
| S3 Auth | `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout` | Fiori app, clients | Built-in login, profile, password |
| S4 Health | `/health`, `/api/v1/health` | CF / Kubernetes probes | Liveness, configuration summary, housekeeping metrics |
| S5 CLI / GUI | `uim-alert-notification-cli`, GtkD browser | Administrators, scripts | All operations against the same storage (`send`, `preview`, `retry`, `snooze`, …) |

All channels use one engine (the OData engine over the driving ports), so they behave the same way.

## 5. Logical / operational viewpoint (L2 / L3)

```
 [Browser: Fiori app]     ──HTTPS──▶ [Approuter (XSUAA)] ──HTTPS + JWT──▶ [Alert Notification service]
 [Producer / CI / monitor] ──HTTPS + JWT (scope Produce)─────────────────▶ [Alert Notification service]
 [Consumer application]   ──HTTPS + JWT (scope Read)──────────────────────▶ [Alert Notification service]
 [Alert Notification service] ──▶ [Document store: memory | JSON file | SQLite | MongoDB]
 [Alert Notification service] ──▶ [Structured log (stdout)]
 [Alert Notification service] ··▶ [Mail / chat / webhook / ITSM / on-call]   (IDeliveryChannel; simulated)
```

| Exchange | From → To | Content | Protocol |
|---|---|---|---|
| IE1 | UI → service | Entity reads and writes, actions | OData v4 JSON over HTTPS, `Accept-Language` |
| IE2 | UI → auth | Credentials → access token | JSON over HTTPS |
| IE3 | Producer → service | Events (UIM or SAP payload format) | JSON over HTTPS |
| IE4 | Consumer → service | Stored and undelivered events | JSON over HTTPS |
| IE5 | Approuter → service | Requests forwarded with the XSUAA token | HTTPS, `Authorization: Bearer` |
| IE6 | Service → channel | The event rendered for one action and destination | Port `IDeliveryChannel` (SMTP / HTTPS in a real adapter) |
| IE7 | Service → store | Records (flat JSON documents per collection `ans.*` and tenant) | In-process, file I/O, SQLite, MongoDB wire protocol |
| IE8 | Service → log | Audit events and service events | JSON lines |

## 6. Logical data model (L7)

| Entity | Key | Main attributes | Relations |
|---|---|---|---|
| Condition | id | name (unique), propertyKey, tagKey, predicate, propertyValue, mandatory, labels | used by subscriptions |
| Action | id | name (unique), type, state, destination, labels, deliveredCount, failedCount, lastDeliveredAt, lastFailedAt | fallback action (one level); used by subscriptions |
| Subscription | id | name (unique), state, snoozedUntil, labels, matchedCount, lastMatchedAt | conditions (1..n), actions (1..n) |
| AlertEvent | id | eventType, category, severity, subject, body, region, resourceName, resourceType, resourceInstance, tags, eventTimestamp (immutable after creation) | deliveries |
| Delivery | id | status, attempts, lastAttemptAt, nextAttemptAt, deliveredAt, message, viaFallback, test, actionType (copy) | event, subscription, action |
| UserAccount | id (user name) | displayName, email, language, passwordHash, roles, lock state | roles |
| Role | id | name, scopes, builtIn | assigned to users |
| LogEntry | id | category, severity, eventType, subject, message, details | actor = createdBy |

Every entity also carries `tenantId`, `createdAt`, `createdBy`, `updatedAt` and `updatedBy`. The routing status
and the delivery counts of an event, the activity of a subscription, and the expression of a condition are computed
when a row is read.

## 7. Resource viewpoint (P1 / P2)

| Component | Type | Responsibility |
|---|---|---|
| `domain/*` | D modules | Entities and their rules; value rules (event types, tags, regions, e-mail addresses, URLs); matching (`services/matching.d`); delivery summaries and fallback selection (`services/routing.d`); the delivery status network; roles; EN/DE catalog |
| `ports/*` | D interfaces | Driving use case ports; driven repository ports; the gateway `IDeliveryChannel`; messaging and unit of work ports |
| `application/*` | D classes | Interactors (configuration, events, deliveries, access, housekeeping) with authorization, cross-entity rules and auditing; the `DeliveryDispatcher` (preview, route, attempt, retry, fallback, test); statistics, capabilities, demo data |
| `persistence/*` | D classes | Generic document repository (including due deliveries and events before a cutoff), compile-time entity mapping, batching file store, SQLite store, MongoDB store |
| `infrastructure/*` | D classes | Configuration layering, JWT issuing, PBKDF2 hashing, the simulated delivery channel, language middleware, audit trail, housekeeping worker, composition root |
| `presentation/*` | D classes | EDM model, OData engine, row builders and payload normalizer (SAP format), REST, auth, health, static Fiori app, CLI, GtkD GUI |
| `frontend/` | OpenUI5 app | Shell (side navigation, EN/DE switch, user menu); 5 pages (Overview, Events, Routing, Deliveries, Administration); dialogs for event, condition, action, subscription, snooze, user and role; session model; i18n |
| `approuter/` | Node.js | XSUAA login, CSRF, routing to the service, serving the app on BTP |

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry): `mta.yaml`

* The module `alert-notification-srv` is built with ldc2 and runs on the binary buildpack. It uses
  `ALERT_NOTIFICATION_STORAGE=mongodb` and has a health check on `/health`.
* The module `alert-notification-approuter` serves the frontend and forwards the token.
* Resources:
  * `alert-notification-xsuaa`, configured by `xs-security.json`: scopes Read, Produce, Operate, Configure and Admin;
    five role templates and role collections; and the authorities Read and Produce for client-credentials producers.
  * `alert-notification-mongodb`, an existing service.
  * `alert-notification-config`, a user-provided service with runtime overrides.

### Kubernetes: `k8s/`

* A ConfigMap holds the `ALERT_NOTIFICATION_*` settings (port 8131, MongoDB storage, JWT login). An optional Secret
  (from `secret.example.yaml`) holds the JWT secret, the admin password and the MongoDB URI.
* The Deployment has probes on `/health` and resource limits; with MongoDB it can scale out. A ClusterIP Service
  exposes port 8131.

### Container

* `backend/Dockerfile` builds in two stages: an ldc build, then an Ubuntu runtime with libsqlite3, a non-root user,
  port 8131 and a `/data` volume.

## 9. Standards profile (A8)

| Area | Standard |
|---|---|
| API | OData v4.0 (JSON format, CSDL XML, $batch), REST/JSON, HTTP/1.1 |
| UI | SAP Fiori 3 design (sap_fiori_3 theme), OpenUI5 1.120 |
| Security | OAuth 2.0 bearer tokens and client credentials, JWT (RFC 7519), HS256 / RS256, PBKDF2 (RFC 8018), XSUAA scopes |
| Addresses | E-mail addresses (RFC 5322 subset), HTTP(S) URLs (RFC 3986), the reserved `.invalid` domain (RFC 2606) for failing destinations |
| Data | ISO 8601 timestamps (UTC), Unix seconds accepted in the SAP payload format, JSON (RFC 8259) |
| i18n | BCP 47 language tags, `Accept-Language` / `Content-Language`, `.properties` resource bundles |
| Deployment | MTA (SAP), Kubernetes manifests, OCI container images |

## 10. Security and constraints

| Topic | Measure |
|---|---|
| Authentication | XSUAA (RS256) on BTP; otherwise the built-in login (HS256, `jwtSecret` ≥ 32 characters, TTL 1 h). The `open` mode is for development only, and the UI warns about it |
| Authorization | Scopes on entity sets and actions (engine), checked again in every use case. Producers only need Produce. Deliveries cannot be written; retries need Operate; deleting events needs Configure |
| Integrity of events | Events cannot be changed after they are sent. Their time may lie at most one hour in the future, and tags and lengths are limited |
| Destinations | E-mail lists (at most 50 addresses) and URLs are validated. Destinations appear only in the action rows, which need Read, never in deliveries or the log |
| Passwords | PBKDF2-HMAC-SHA256 (120 000 iterations, random salt), constant-time compare, policy of at least 10 characters and not only digits |
| Brute force | Accounts are locked temporarily after 5 failed logins (15 min); unknown users and wrong passwords get the same answer |
| Administration safety | The last unlocked administrator cannot be removed, locked or lose Admin; the scopes of the built-in Administrator role are fixed |
| Data protection | Responses never contain password hashes. The audit log carries ids and field names, not event bodies. Events and their deliveries are removed after `eventRetentionDays` |
| Input | Payloads are validated against the EDM (unknown properties are refused, list members must be lists). The request limit is 1 MiB |
| Secrets | `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored |
| Tenancy | Every record is keyed by tenant; the tenant comes from the token (`zid`) |

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal / clean architecture under `backend/source/uim/platform/alert_notification/` | Business rules can be tested without HTTP or storage, and adapters can be replaced |
| AD2 | Matching as a pure domain service (`domain/services/matching.d`) with the SAP semantics (mandatory; property groups or-within, and-across; severity ranks) | Deterministic and unit-testable. The preview, the router and the tests share one definition |
| AD3 | Delivery behind the gateway port `IDeliveryChannel`, simulated by host (`.invalid` fails) | Retries, fallbacks and undelivered events can be developed, tested and demonstrated on every storage without external systems; a real SMTP / HTTP client is an adapter |
| AD4 | An application service `DeliveryDispatcher` shared by the event, action, delivery and housekeeping use cases | Routing, attempts, back-off, fallback and auditing live in one place; the use cases add authorization and their own rules |
| AD5 | A delivery per event and action (deduplicated across subscriptions), with its own status network | One notification per channel; every attempt is traceable; the event status is a summary of its deliveries |
| AD6 | Retries run in the housekeeping (due deliveries), with exponential back-off capped at one day; one fallback level | No timers or queues are needed, it works the same in every storage, and fallback chains cannot loop |
| AD7 | Events are immutable; routing happens once at creation | The audit trail and the deliveries stay consistent; a corrected event is a new event (*Send again* in the UI) |
| AD8 | State changes, snoozes, tests and retries are actions, not PATCHes | Their scope (Operate) differs from maintenance (Configure), and side effects and auditing always run |
| AD9 | One OData engine for OData, REST, CLI and GUI; REST also accepts the SAP producer format | Validation, authorization and messages are the same everywhere; existing SAP producers can switch |
| AD10 | A generic document store (memory, file, SQLite, MongoDB) with compile-time entity mapping | One code path for four storages; a new attribute is persisted without mapping code |
| AD11 | Built-in JWT login next to XSUAA | Runs outside BTP with real users and roles; tokens use XSUAA-compatible claims |
| AD12 | uim-framework 26.11.3 (`uim.service`), like the other redesigned platform services | 26.12.1 changes the audit timestamps of `TenantEntity`; upgrade together with the other services |
