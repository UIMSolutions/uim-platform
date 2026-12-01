# UIM UI Flexibility

A UI flexibility service in the style of the SAPUI5 flexibility services of SAP BTP: registered SAPUI5
applications get **key user adaptations** (UI changes in layers), **view variants**, **drafts and versions** with
activation and reactivation, and **end-user personalization** — and every app can load its **flex data** (what to
apply at start-up) per user.

- **Backend:** D, uim-framework 26.11.3 (`uim.service`) and vibe.d 0.10.5, hexagonal / clean architecture
- **Frontend:** SAP Fiori 3 / OpenUI5 1.120, English and German
- **Identity and access management:** built-in login with users, roles and JWT (HS256), or SAP XSUAA behind the approuter
- **Storage:** memory, JSON file, SQLite database or MongoDB
- **Adapters:** OData v4 (with Fiori annotations), REST, CLI, GtkD desktop GUI

Architecture: [uml.md](uml.md) (UML) and [nafv4.md](nafv4.md) (NAF v4).

## Concepts

| Concept | Meaning |
|---|---|
| **Application** | A registered SAPUI5 app; its id is the flex reference (component name, e.g. `sales.orders.manage`). Status, validity and switches for adaptation and personalization decide whether it is *served*. |
| **Layer** | `VENDOR` → `PARTNER` → `CUSTOMER_BASE` (delivered) → `CUSTOMER` (key users) → `USER` (one end user). Content is applied in this order. |
| **Change** | One UI change (`changeType` such as `rename`, `hideControl`, `moveControls`, `addFields`) for a control (`selector`) with a JSON `content`. |
| **Variant** | A saved view of a variant management control (`persistencyKey`): filters, columns, sorting. USER variants are private or public; CUSTOMER variants are public. One default per control, layer and owner. |
| **Version** | A snapshot of the CUSTOMER layer. The **draft** is a copy of the active version that key users edit; activating it makes it the version all users get. Inactive versions can be reactivated. |
| **Personalization** | Settings of one user for one control and aspect (`columns`, `sort`, `filter`, `group`, `layout`, …). |
| **Flex data** | Delivered layers + the active CUSTOMER version (or the draft preview) + the caller's USER layer, in apply order, with an ETag. |

### Business rules (enforced by the use cases)

- Only active applications within their validity are served and accept new content; adaptation and
  personalization can be switched off per application.
- The first CUSTOMER change or variant opens the draft (a copy of the active version). Content of active and
  inactive versions is read only. One draft per application.
- Activating the draft gives it the next version number; the previous active version turns inactive.
  Reactivating an inactive version is refused while a draft is open. The active version cannot be deleted.
  Inactive versions beyond `keepInactiveVersions` are removed on activation.
- USER layer content belongs to one user: others neither see nor change it (administrators may, for support).
  Public USER variants are visible to everybody but changed only by their author.
- Variant names are unique per control, layer and owner / version; personalization is unique per
  application, user, control and aspect.
- JSON contents must be JSON objects of at most `maxContentBytes`; an application has at most
  `maxChangesPerApplication` changes.
- Deleting an application removes all of its content; deleting a user removes the user's personalization.

## Identity and access management

| `authMode` | Behaviour |
|---|---|
| `jwt` | Built-in login: `POST /auth/login` checks user name and password (PBKDF2-SHA256, salted) and issues an HS256 JWT with XSUAA-compatible claims (`zid`, `user_name`, `scope[]`, `roles[]`, `locale`). Every API call needs `Authorization: Bearer …`. |
| *XSUAA binding* | Always wins: RS256 tokens of the approuter are verified with the `verificationkey`; login happens in the approuter. |
| `open` | No authentication (local development only): everybody has every scope. |

### Scopes and roles

| Scope | Grants | Implies |
|---|---|---|
| `Read` | applications, changes, variants, versions, flex data | |
| `Personalize` | the own USER layer: changes, variants, settings, reset | Read |
| `Adapt` | key user adaptation in the draft (CUSTOMER layer), open and discard drafts | Personalize |
| `Publish` | activate drafts, reactivate and delete versions | Adapt |
| `Manage` | register applications, delivered layers (VENDOR, PARTNER, CUSTOMER_BASE), demo content | Publish |
| `Admin` | users, roles, audit log, personalization of other users | Read |

Built-in roles (also the role templates of [approuter/xs-security.json](approuter/xs-security.json)):
**Viewer**, **EndUser**, **KeyUser**, **Publisher**, **Manager**, **Administrator**. Own roles combine any scopes.
The OData engine checks the scope of the entity set; the use cases check the scope of the layer (USER →
Personalize, CUSTOMER → Adapt, delivered → Manage) and the owner.

Safeguards: failed logins lock an account temporarily (`maxFailedLogins`, `lockSeconds`); unknown users and
wrong passwords answer alike; a password policy (`minPasswordLength`, not only digits); at least one unlocked
administrator always remains (also when roles change); users cannot lock or delete themselves.

### Login flow

1. The Fiori app asks `GET /auth/config`; in `jwt` mode it shows the login dialog (user, password, optional
   tenant, language).
2. `POST /auth/login` → `{access_token, expires_in, user}`; the token is kept per browser tab
   (`sessionStorage`) and sent with every OData and REST request; the app logs out shortly before it expires.
3. `GET /auth/me`, `PATCH /auth/me` (display name, e-mail, language), `POST /auth/password`, `POST /auth/logout`.

On the first start in `jwt` mode the service creates the user `admin` (password from `adminPassword`, or a
generated one written once to the log).

### Audit log

Logins (also failed ones), password and profile changes, users and roles, applications, changes, variants,
drafts, activations and resets are written to the structured log and to the persistent audit log
(Administration → Audit Log; retention `logRetentionDays`, purged hourly). Entries carry ids and field names —
never passwords or contents.

## Internationalization (English, German)

- **UI:** `frontend/i18n/i18n.properties` and `i18n_de.properties` (same keys). The language comes from the
  user's profile, the EN/DE switch in the shell bar or the login dialog, else the browser; it is kept in
  `localStorage` and applied before UI5 starts.
- **Backend messages:** business errors carry a message key and are rendered per request in the language of
  `Accept-Language` (the UI5 OData model sends it) or `?sap-language=de` — for OData, REST, `/auth` and the
  CLI (`--lang=de` or `LANG=de_…`). The catalog is
  [domain/exceptions/messages.d](backend/source/uim/platform/ui_flexibility/domain/exceptions/messages.d); a unit
  test checks that the German catalog has every key.

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | in the process | tests, demos |
| `file` | one JSON snapshot (`dataFile`), atomic writes, one write per batch | development, single node |
| `sqlite` (alias `database`) | SQLite database (`databaseFile`), WAL, one transaction per batch | single node, larger data |
| `mongodb` | MongoDB (`mongoUri`, `mongoDatabase`); a bound `mongodb` service in `VCAP_SERVICES` provides the URI | several instances, Kubernetes, BTP |

Server, CLI and GUI can share the same file, database or MongoDB.

## Project layout

```
ui-flexibility/
├── mta.yaml                       SAP BTP: backend + approuter + XSUAA + MongoDB + config service
├── backend/
│   ├── dub.sdl                    configurations defaultRun (server), cli, gui, defaultTest
│   ├── config/default.json        defaults (overridden by UIFLEX_* env vars and VCAP_SERVICES)
│   ├── Dockerfile, Containerfile
│   ├── tests/flexibility_flows.d  end-to-end flows on every storage
│   └── source/
│       ├── app.d · cli.d · gui.d  entry points
│       └── uim/platform/ui_flexibility/
│           ├── domain/            entities, types (ids, scopes, Caller), enumerations, exceptions + messages (en/de), services
│           ├── ports/             use case, repository, storage, gateway and messaging ports
│           ├── application/       DTOs, use cases, statistics, capabilities, demo content
│           ├── persistence/       document repositories, mappers, records, storages (memory, file, sqlite, mongodb)
│           ├── infrastructure/    configuration, security (JWT, PBKDF2), i18n, logging, monitoring, worker, container
│           └── presentation/      odata, http (REST, auth, health), web, cli, gui
├── frontend/                      SAP Fiori 3 / OpenUI5 app (views, controllers, fragments, model, i18n, localService, test)
├── approuter/                     xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
└── k8s/                           configmap, secret example, deployment (+ PVC), service
```

## Build and run

Requirements: dmd ≥ 2.110 or ldc2 ≥ 1.40, dub, `libsqlite3` (`libsqlite3-dev` to build), OpenSSL; GtkD 3 for the GUI.

```sh
cd backend
dub build                          # server  → build/uim-ui-flexibility-platform-service
dub build --config=cli             # CLI     → build/uim-ui-flexibility-cli
dub build --config=gui             # GtkD    → build/uim-ui-flexibility-gui
dub test                           # unit tests + end-to-end flows
```

### Local development

```sh
cd backend
./build/uim-ui-flexibility-platform-service
# config/default.json: port 8098, storage file, authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8098/app/index.html   (log on as admin; "Create Demo Content" in an empty tenant)
# OData:     http://localhost:8098/odata/v4/ui-flexibility/$metadata
# REST:      http://localhost:8098/api/v1/flexibility/capabilities
# Health:    http://localhost:8098/health

# without login (development only), in SQLite
UIFLEX_AUTH_MODE=open UIFLEX_STORAGE=sqlite ./build/uim-ui-flexibility-platform-service

# MongoDB
UIFLEX_STORAGE=mongodb UIFLEX_MONGO_URI=mongodb://127.0.0.1:27017 ./build/uim-ui-flexibility-platform-service
```

### CLI

```sh
./build/uim-ui-flexibility-cli help
./build/uim-ui-flexibility-cli seed
./build/uim-ui-flexibility-cli apps
./build/uim-ui-flexibility-cli versions sales.orders.manage
./build/uim-ui-flexibility-cli activate sales.orders.manage --title="Q4 adaptation"   # its draft
./build/uim-ui-flexibility-cli flex-data sales.orders.manage --user=ada --draft
./build/uim-ui-flexibility-cli reset sales.orders.manage --for=ada
./build/uim-ui-flexibility-cli logs --severity=warning --lang=de
./build/uim-ui-flexibility-cli passwd admin "a new long password"
./build/uim-ui-flexibility-cli token admin                  # JWT for scripts (needs a configured jwtSecret)
./build/uim-ui-flexibility-cli list Changes --filter="layer eq 'CUSTOMER'" --database-file=data/ui-flexibility.db
```

Storage options of CLI and GUI: `--storage=…`, `--data-file=…`, `--database-file=…`, `--mongo-uri=…`.

### Container / Kubernetes / BTP

```sh
# from ui-flexibility/
docker build -f backend/Dockerfile -t uim-platform/ui-flexibility .      # podman: backend/Containerfile
docker run -p 8098:8098 -e UIFLEX_JWT_SECRET=$(openssl rand -base64 48) \
  -e UIFLEX_ADMIN_PASSWORD='change me now please' -v flex-data:/data uim-platform/ui-flexibility

cp k8s/secret.example.yaml k8s/secret.yaml   # fill in, then
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-ui-flexibility_3.0.0.mtar
```

On BTP the approuter serves the Fiori app and logs users in (XSUAA); the backend verifies the forwarded tokens.
With several instances use `mongodb`.

## APIs

### OData v4 — `/odata/v4/ui-flexibility`

Entity sets `Applications`, `Changes`, `Variants`, `Versions`, `Personalizations`, `Users`, `Roles`,
`LogEntries`, singleton `Statistics`; `$filter`, `$orderby`, `$top`, `$skip`, `$count`, `$search`, `$select`,
`$batch`. Actions: `OpenDraft`, `DiscardDraft`, `ActivateVersion`, `ResetPersonalization`, `LoadFlexData`,
`UnlockUser`, `PurgeLogs`, `SeedDemoData`. `$metadata` carries UI annotations (LineItem, SelectionFields,
HeaderInfo) and the scopes.

### REST — `/api/v1/flexibility`

| Method | Path | |
|---|---|---|
| GET | `/flex/data/{app}[?draft=true]` | flex data for the caller (`ETag`, `If-None-Match` → 304) |
| GET/POST | `/{resource}` | list (OData query options) / create — `applications`, `changes`, `variants`, `versions`, `personalizations`, `users`, `roles`; `logs` read only |
| GET/PUT/PATCH/DELETE | `/{resource}/{id}` | read / partial update / delete |
| GET | `/applications/{id}/changes·variants·versions·personalizations` | content of an application |
| POST / DELETE | `/applications/{id}/draft` | open / discard the draft |
| POST | `/applications/{id}/reset-personalization` | `{userId?}` |
| POST | `/versions/{id}/activate` | `{title?}` |
| POST | `/users/{id}/unlock`, `/logs/purge`, `/demo-data` | |
| GET | `/statistics`, `/capabilities`, `/meta` | |

JSON contents may be sent as objects (REST) or as text (OData). Errors: `{"error": {code, message, requestId,
target}}` with 400/401/403/404/409/413/422/500, messages in the caller's language.

### Auth and health

`/auth/config`, `/auth/login`, `/auth/me` (GET, PATCH), `/auth/password`, `/auth/logout`; `/health` and
`/api/v1/health` (status, storage, security, housekeeping counters).

## Configuration

`backend/config/default.json` → `config/<UIM_PROFILE>.json` → `UIFLEX_<KEY>` (camelCase → UPPER_SNAKE, e.g.
`UIFLEX_MONGO_URI`) → Cloud Foundry (`PORT`, `VCAP_SERVICES`: user-provided service `ui-flexibility-config`,
a `mongodb` binding, `xsuaa`) → command line.

| Key | Default | |
|---|---|---|
| `port` | 8098 | |
| `storage` | `memory` (`file` in default.json) | `memory`, `file`, `sqlite`/`database`, `mongodb` |
| `dataFile` / `databaseFile` | `data/ui-flexibility.json` / `.db` | |
| `mongoUri` / `mongoDatabase` | `mongodb://127.0.0.1:27017` / `uim_ui_flexibility` | credentials are masked in `config` output |
| `authMode` | `open` (`jwt` in default.json) | `open`, `jwt`; an XSUAA binding wins |
| `jwtSecret` | random per start | ≥ 32 characters; set it so tokens survive restarts |
| `tokenTtlSeconds` | 3600 | |
| `adminUser` / `adminPassword` | `admin` / generated | first start in jwt mode |
| `passwordIterations`, `minPasswordLength`, `maxFailedLogins`, `lockSeconds` | 120000, 10, 5, 900 | |
| `defaultLanguage` | `en` | `en`, `de` — messages without Accept-Language |
| `maxContentBytes`, `maxChangesPerApplication`, `keepInactiveVersions` | 262144, 5000, 20 | |
| `logRetentionDays`, `persistAuditLog`, `housekeepingIntervalSeconds` | 30, true, 3600 | |
| `apiPath`, `odataPath`, `frontendDir`, `defaultTenant`, `workerTenants` | | |

## Tests

```sh
cd backend && dub test                 # 41 modules: domain, use cases, storages, OData, i18n, flows
UIFLEX_TEST_MONGO_URI=mongodb://127.0.0.1:27017 dub test   # also runs the flows on MongoDB
# frontend (served by the backend):
#   http://localhost:8098/app/test/unit/unitTests.qunit.html
#   http://localhost:8098/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

## License

Apache 2.0 — see [LICENSE](../LICENSE).
