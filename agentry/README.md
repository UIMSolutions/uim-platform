# Agentry Service

A metadata-driven mobile application platform in the style of **SAP BTP Agentry**: author app definitions, release versions, enroll devices, track data synchronisation with SAP backends and roll out deployments. Multi-tenant, with its own login, users and roles or with XSUAA on SAP BTP.

- **Backend:** D + vibe.d 0.10.x, hexagonal / clean architecture
- **Interfaces:** REST (`/api/v1`), vibe.d REST interface (`/rest/v1`), **OData v4** (`/odata/v4/agentry`), **command line** (`uim-agentry-cli`), **GtkD desktop GUI** (`uim-agentry-gui`)
- **Web console** (`/ui`): server-rendered with Diet templates, tabler.io and htmx, all served by the service itself; collapsible navigation and context sidebars, roles and rights, file storage, monitoring
- **Languages:** English, German, French, Spanish, Japanese and Turkish in the web console and the Fiori app
- **Frontend:** SAP Fiori 3 / OpenUI5 app: login, central search, notifications, help, user menu (profile, settings, language, password)
- **Deployment:** SAP BTP Cloud Foundry (`mta.yaml`, approuter, XSUAA, SaaS registry), Docker/Podman, Kubernetes

## Project layout

```
agentry/
├── mta.yaml                    MTA descriptor: backend + approuter + XSUAA + SaaS registry
├── backend/                    D / vibe.d service
│   ├── dub.sdl                 configurations: defaultRun (server), cli, gui, defaultTest …
│   ├── config/default.json     default configuration
│   ├── views/                  Diet templates of the web console; assets/ (tabler.io, htmx, icons), i18n/ (texts)
│   ├── source/app.d            HTTP server composition root
│   ├── source/cli.d            CLI entry point
│   ├── source/gui.d            GtkD entry point
│   └── source/uim/platform/agentry/
│       ├── domain/             entities, types, enumerations, services (validator, lifecycle), exceptions
│       ├── ports/              driving (usecases, services, AgentryPorts) + driven (repositories, storages, messaging, gateways)
│       ├── application/        use cases, statistics service, DTOs
│       ├── persistence/        repositories, JSON snapshot storage, mappers, records
│       ├── infrastructure/     configuration, logging, security (gate, passwords, tokens), clients (backend probe), monitoring, workers, DI container
│       └── presentation/       http, rest, odata, web (console), cli, gtk (+ shared operations / payloads / tabular)
│   └── tests/                  end-to-end tests: api_test.py (APIs), console_test.py (console, files, monitoring)
├── frontend/                   SAP Fiori 3 / OpenUI5 app; model/resources.js describes all lists, forms and actions
├── approuter/                  @sap/approuter: xs-app.json, xs-security.json, default-env.json (local only)
└── k8s/                        Kubernetes manifests
```

## Architecture

Dependencies point inwards only. Every presentation adapter (web console, REST, REST interface, OData, CLI, GUI) receives the same `AgentryPorts` bundle of driving-port interfaces from the DI `Container`, so business rules exist exactly once.

```
 Web ─┐  REST ─┐  OData ─┐  CLI ─┐  GtkD ─┐
      └────────┴─────────┴───────┴────────┴──▶ AgentryPorts (IManage…UseCase, IAgentryStatisticsService)
                                          │
                                 application/usecases ──▶ domain (validator, lifecycle rules)
                                          │
              ┌───────────────────────────┼─────────────────────────────┐
     I…Repository ports            IBackendProbe              IAgentryEventPublisher
              │                           │                             │
 persistence (memory | JSON snapshots)  HttpBackendProbe        LogEventPublisher
```

### Business rules

| Object | Lifecycle | Notable rules |
|---|---|---|
| Mobile application | draft → active ⇄ deprecated → archived | unique package name per tenant, reverse-domain package name |
| App definition | draft → published → archived → draft | metadata (JSON/XML) is syntax-checked; only valid drafts can be published; published metadata is immutable |
| App version | pending → published ⇄ deprecated → withdrawn | requires a published definition of the same application and an artifact URL; version numbers unique per app |
| Device | enrolled → active ⇄ suspended → removed | inherits the application platform; a completed sync activates it and records the installed version |
| Sync session | pending → inProgress → completed / failed / cancelled (failed → pending = retry) | suspended/removed devices may not sync; watchdog fails sessions running longer than `syncTimeoutMinutes` |
| Backend connection | inactive / active / error / testing | `TestBackendConnection` probes the URL; changing the URL resets the status |
| Metadata object | – | module, object, transaction, fetch, action, screen set, rule, report, step, tables, style, global; belongs to a draft definition; `GenerateAppDefinition` checks all references and compiles the document |
| Data table | – | JSON records with unique keys; the revision increases when the records change |
| Transmit configuration | – | connection behaviour of the client per network; the lowest priority number wins |
| Client transaction | queued → applied / failed / discarded (failed → queued = retry) | captured on a device; suspended/removed devices are rejected |
| Push message | draft → sent / failed | needs a push gateway, an application with push enabled and devices with a push token |
| Stored file | – | unique path per tenant; the content never changes; size limits per file and tenant |
| Deployment | pending → deploying → deployed / failed → rolledBack | only published versions; start resolves target devices by scope (device / group / tenant); rollback records the previously deployed version |

Use case results map to HTTP status codes uniformly: `400` invalid input, `404` not found, `409` duplicate, `422` business rule / lifecycle violation.

## Login, roles and tenants

`authMode` selects who authenticates the callers. Every API request passes the `SecurityGate`; only the health check, `/auth/config`, `/auth/login` and the static files of the app are public.

| Mode | Use | Identity |
|---|---|---|
| `jwt` (default) | standalone | built-in login: `POST /auth/login` returns a session token (HS256) |
| `xsuaa` | SAP BTP, selected automatically by an XSUAA binding | RS256 token forwarded by the approuter; signature, expiry and audience are verified |
| `open` | local development only | none: `X-Tenant-Id` / `X-User-Id` are trusted and everybody may do everything |

**First start.** In the mode `jwt` the service creates the user `admin` in the provider tenant. Set `AGENTRY_ADMIN_PASSWORD`, or take the generated password from the log (it must be changed at the first login). Forgotten: `uim-agentry-cli users reset-password admin`.

**Roles** bundle scopes. The built-in roles cannot be changed; copy one or create your own. The page *Rights* of the web console shows a matrix of all roles and grants or revokes a right with one click, lists the effective rights of every user, and the rights each area needs.

| Scope | Allows | viewer | operator | developer | administrator |
|---|---|---|---|---|---|
| `Read` | see everything except the administration | ✓ | ✓ | ✓ | ✓ |
| `Operate` | sync sessions, client transactions, push messages, connection tests, file uploads | | ✓ | ✓ | ✓ |
| `Manage` | applications, metadata, versions, devices, connections, deployments; delete files | | | ✓ | ✓ |
| `Admin` | users, roles, audit log; in the provider tenant also tenants | | | | ✓ |

On SAP BTP the scopes come from the role collections: `AgentryViewer` → `Read`, `AgentryOperator` → `Read`, `Operate`, `AgentryAdmin` → all. Users and roles are then maintained in the cockpit and hidden in the app.

- Passwords are stored as salted PBKDF2-HMAC-SHA256 hashes. `maxFailedLogins` failures lock a user for `lockMinutes`.
- Role changes and locks apply to open sessions at once; a new password ends all other sessions.
- The last active administrator cannot be deleted, locked or demoted.
- Every change and every login attempt is written to the audit log.

**Tenants** are completely separated; the tenant always comes from the verified session, never from the request. Administrators of the provider tenant create tenants with a first administrator, plan (`free`, `standard`, `enterprise`) and limits, suspend them, or delete them **with all data**. On SAP BTP the SaaS registry does this through `/callback/v1.0/tenants/{id}` when a subaccount subscribes or unsubscribes.

## Web console

`http://localhost:8117/ui`, with the same login as the APIs. The pages work with every object of the platform.

- **Left sidebar:** navigation, reduced to what the caller may see. Collapses to icons (button at the bottom or `Alt`+`[`).
- **Right sidebar:** caller, roles and rights, notifications, help for the page. Collapses completely (button in the header or `Alt`+`]`). The browser remembers both states.
- **Language:** the choice in the header, else the profile, else the browser. Reasons for a refused change come from the service in English, after a translated summary.
- **Security:** session token in an `HttpOnly`, `SameSite=Strict` cookie, a CSRF token for every change, and a content security policy without inline scripts or styles.
- **Monitoring** (administrators of the provider tenant): requests per area and the recent log since the start, also as `GET /api/v1/agentry/monitoring`.

Texts are in `backend/views/i18n/<language>.properties`; the unit tests require the same keys and placeholders in all languages. To add a language, also extend `supportedLanguages` (`domain/services/languages.d`) and, for the Fiori app, `model/settings.js`, `index.html` and `manifest.json`. Templates, texts and assets are compiled into the binary: run `dub build` after a change.

## File storage

Release artifacts, manuals and logs, in folders and optionally assigned to an application. Every tenant has its own area and quota. The content is stored in `fileDir`, the metadata like all other objects. Files are always delivered as a download, never displayed.

```bash
curl -H "Authorization: Bearer $TOKEN" -F file=@handbook.pdf -F folder=docs/2026 http://localhost:8117/api/v1/agentry/files
curl -H "Authorization: Bearer $TOKEN" -OJ http://localhost:8117/api/v1/agentry/files/<id>/content
uim-agentry-cli files upload handbook.pdf --folder=docs/2026
```

Uploads are not scanned for malware.

## Building and running

```bash
cd backend
dub build                      # server  → build/uim-agentry-platform-service
dub build --config=cli         # CLI     → build/uim-agentry-cli
dub build --config=gui         # GtkD    → build/uim-agentry-gui   (needs GTK 3.24)
dub test                       # unit tests
python3 tests/api_test.py      # end-to-end test of the APIs (starts its own server on temporary data)
python3 tests/console_test.py  # the same for the web console, files and monitoring
```

Server, CLI and GUI share the same data when `storage` is `file` (one JSON snapshot per collection in `dataDir`, written atomically and reloaded when another process changes it).

```bash
./build/uim-agentry-platform-service          # http://localhost:8117 — console at /ui, Fiori app at /index.html
./build/uim-agentry-cli help
./build/uim-agentry-gui --tenant=default
```

### CLI examples

```bash
uim-agentry-cli apps create --name="Field Service" --package=com.example.fs --platform=ios --offline
uim-agentry-cli definitions create --app=<appId> --name=Main --file=definition.json
uim-agentry-cli definitions publish <defId>
uim-agentry-cli versions create --app=<appId> --definition=<defId> --version=1.0.0 --artifact=https://cdn/fs.ipa
uim-agentry-cli versions publish <verId>
uim-agentry-cli devices enroll --app=<appId> --name=Tech-01 --os=17.4 --group=north
uim-agentry-cli deployments create --version=<verId> --scope=group --group=north
uim-agentry-cli deployments start <depId>
uim-agentry-cli connections test <conId>
uim-agentry-cli stats --json
uim-agentry-cli metadata create --body='{"definitionId":"<defId>","type":"module","name":"Work"}'
uim-agentry-cli tenants list
uim-agentry-cli users reset-password admin
```

CLI and GUI work directly on the data directory and do not ask for a login: protect it with file permissions.

Exit codes: `0` success, `1` rejected by the service, `2` usage error.

## Configuration

Precedence (lowest → highest): compiled defaults → `config/default.json` (or `AGENTRY_CONFIG_FILE`) → environment → `VCAP_SERVICES` credentials of a service named/tagged `agentry-config`.

| Key | Environment | Default |
|---|---|---|
| `host` / `port` | `AGENTRY_HOST` / `AGENTRY_PORT`, `PORT` | `0.0.0.0` / `8117` |
| `logLevel` | `AGENTRY_LOG_LEVEL` | `info` |
| `storage` | `AGENTRY_STORAGE` | `file` (`memory` = volatile) |
| `dataDir` | `AGENTRY_DATA_DIR` | `data` |
| `defaultTenant` | `AGENTRY_DEFAULT_TENANT` | `default` |
| `odataPath` | `AGENTRY_ODATA_PATH` | `/odata/v4/agentry` |
| `frontendDir` | `AGENTRY_FRONTEND_DIR` | `../frontend` (`""` = off) |
| `consolePath` | `AGENTRY_CONSOLE_PATH` | `/ui` (`""` = off) |
| `fileDir` | `AGENTRY_FILE_DIR` | `files` in `dataDir` |
| `maxFileMb` / `maxStorageMb` | `AGENTRY_MAX_FILE_MB` / `AGENTRY_MAX_STORAGE_MB` | `32` / `1024` per tenant (`0` = unlimited storage) |
| `tlsCertFile` / `tlsKeyFile` | `AGENTRY_TLS_CERT_FILE` / `AGENTRY_TLS_KEY_FILE` | – (HTTP); PEM files, both or none |
| `probeTimeoutSeconds` | `AGENTRY_PROBE_TIMEOUT` | `5` (`0` disables connectivity tests) |
| `watchdogIntervalMinutes` | `AGENTRY_WATCHDOG_INTERVAL` | `0` (off) |
| `syncTimeoutMinutes` | `AGENTRY_SYNC_TIMEOUT` | `60` |
| `watchdogTenants` | `AGENTRY_WATCHDOG_TENANTS` | `default` (in addition to all active tenants) |
| `authMode` | `AGENTRY_AUTH_MODE` | `jwt` |
| `jwtSecret` | `AGENTRY_JWT_SECRET` | random per start; at least 32 characters. Set it to keep sessions over restarts |
| `tokenTtlMinutes` | `AGENTRY_TOKEN_TTL` | `480` |
| `adminUser` / `adminPassword` | `AGENTRY_ADMIN_USER` / `AGENTRY_ADMIN_PASSWORD` | `admin` / generated |
| `passwordIterations` | `AGENTRY_PASSWORD_ITERATIONS` | `600000` |
| `minPasswordLength` | `AGENTRY_MIN_PASSWORD_LENGTH` | `10` (at least 8) |
| `maxFailedLogins` / `lockMinutes` | `AGENTRY_MAX_FAILED_LOGINS` / `AGENTRY_LOCK_MINUTES` | `5` / `15` |
| `providerTenant` | `AGENTRY_PROVIDER_TENANT` | `defaultTenant`; on BTP the subaccount of the XSUAA instance |
| `pushGatewayUrl` / `pushGatewayToken` | `AGENTRY_PUSH_GATEWAY_URL` / `AGENTRY_PUSH_GATEWAY_TOKEN` | – (push disabled) |
| `tenantUrlSuffix` | `AGENTRY_TENANT_URL_SUFFIX` | – (host suffix of subscriber URLs) |

Keep secrets out of `config/default.json`; pass them by environment. Serve the app over HTTPS only, by a proxy or with `tlsCertFile` and `tlsKeyFile`: passwords and tokens are sent as they are.

The push gateway is a service of your own that forwards to APNs, FCM or WNS. It receives `POST {deviceToken, platform, title, body, messageId}` and answers 2xx if it accepts the message.

## APIs

### OData v4 — `/odata/v4/agentry/`

Entity sets (full CRUD, `$filter $orderby $select $top $skip $count $search`): `MobileApplications`, `AppDefinitions`, `AppVersions`, `Devices`, `SyncSessions`, `BackendConnections`, `Deployments`, `MetadataObjects`, `DataTables`, `TransmitConfigurations`, `ClientTransactions`, `PushMessages`, `Users`, `Roles`, `Tenants`, `Files` (no insert: upload by REST), `AuditLog` (read only); singleton `Statistics`.

Unbound actions (`POST`, JSON body with `id` plus parameters, returns the entity):
`SetMobileApplicationStatus(status)`, `ValidateAppDefinition`, `PublishAppDefinition`, `ArchiveAppDefinition`, `PublishAppVersion`, `WithdrawAppVersion`, `SetDeviceStatus(status)`, `StartSyncSession`, `CompleteSyncSession(bytesSent, bytesReceived, recordsSent, recordsReceived)`, `FailSyncSession(errorMessage)`, `CancelSyncSession`, `TestBackendConnection`, `StartDeployment`, `CompleteDeployment(devicesSucceeded, devicesFailed)`, `RollbackDeployment`, `GenerateAppDefinition`, `ApplyTransaction`, `FailTransaction(errorMessage)`, `RetryTransaction`, `DiscardTransaction`, `SendPushMessage`.

`$batch` is not supported — the UI5 model uses `groupId: "$direct"`. `Edm.Int64` values are sent as strings when the client requests `IEEE754Compatible=true`.

### REST — `/api/v1/agentry/<resource>`

`GET/POST /<resource>`, `GET/PUT/DELETE /<resource>/:id` for `mobile-applications`, `app-definitions`, `app-versions`, `devices`, `sync-sessions`, `backend-connections`, `deployments`, `metadata-objects`, `data-tables`, `transmit-configurations`, `client-transactions`, `push-messages`, `users`, `roles`, `tenants`, `audit-log`. `PUT` merges the supplied fields into the stored entity. Health: `GET /api/v1/health`.

| Request | Purpose |
|---|---|
| `POST /auth/login` `{username, password, tenant}` | `{access_token, expires_in, user}`; send it as `Authorization: Bearer …` |
| `GET /auth/me`, `PATCH /auth/me` | own profile |
| `POST /auth/password` `{currentPassword, newPassword}` | new password and new token |
| `POST /auth/logout` | end the session |
| `GET /api/v1/agentry/search?q=&top=` | central search over all objects the caller may see |
| `GET /api/v1/agentry/notifications`, `POST …/notifications/read`, `DELETE …/notifications/:id` | notifications of the caller |
| `POST /api/v1/agentry/files` | upload, `multipart/form-data` with `file` and optionally `folder`, `description`, `applicationId` |
| `GET /api/v1/agentry/files/:id/content` | download; metadata at `/files`, `/files/:id` |
| `GET /api/v1/agentry/monitoring` | request metrics and recent log |
| `GET /api/v1/agentry/client/:deviceId` | configuration of a client: update, transmit configurations, data table revisions |

### vibe.d REST interface — `/rest/v1/agentry/app-definitions`

`GET /`, `GET /:id`, `POST /`, `PUT /:id`, `POST /:id/publish`, `DELETE /:id`.

## Deployment

```bash
mbt build && cf deploy mta_archives/uim-agentry_2.0.0.mtar          # SAP BTP Cloud Foundry
docker build -f agentry/backend/Dockerfile -t uim-platform/agentry .  # from the uim-platform root
kubectl apply -f k8s/
```

**SAP BTP.** Set `provider-subdomain` in `mta.yaml` (or an `.mtaext`) before the deployment. Each subscriber needs a route `https://<subdomain>-uim-agentry.<domain>` to the approuter: map one per subscriber or use a wildcard route on a custom domain.

**Kubernetes.** Create the secret first, otherwise sessions end with every restart and the administrator password is only in the log:

```bash
kubectl -n uim-platform create secret generic agentry-secret \
  --from-literal=AGENTRY_JWT_SECRET="$(openssl rand -base64 48)" \
  --from-literal=AGENTRY_ADMIN_PASSWORD='<password>'
```

`k8s/deployment.yaml` uses an `emptyDir`: replace it by a persistent volume claim, or all data **including users** is lost with the pod. Run a single replica; the snapshot files and logouts are not shared between instances.

For a local approuter see [approuter/README.md](approuter/README.md). The Fiori app can also run standalone with `cd frontend && npm start` (UI5 tooling); tests are under `/test/testsuite.qunit.html` of the running server.

See [uml.md](uml.md) for diagrams and [naf.md](naf.md) for the architecture framework views.

## License

Apache-2.0 — Copyright (c) 2018-2026 Ozan Nurettin Suel
