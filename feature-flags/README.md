# UIM Feature Flags Service

A service for **switching application features on and off without a deployment**, in the style of the *SAP BTP
Feature Flags service*. Each application landscape gets a **service instance**. Its **flags** are boolean or carry
string, number or JSON **variations**. **Targeting rules** give some callers another variation: listed identifiers, a
sticky **percentage rollout** or a comparison of an **attribute**. Applications ask the **evaluation API** for the
values of their flags. The service has a built-in login (JWT) with users and roles, an audit log, notifications,
a central search, and a UI in English and German.

| Part | Technology | Path |
|---|---|---|
| Backend | D, vibe.d 0.10.7, uim-framework 26.12.1 (`uim.service`), hexagonal / clean architecture | [backend/](backend/) |
| Frontend | SAP Fiori 3 / OpenUI5 1.120 (English, German) | [frontend/](frontend/) |
| Approuter | `@sap/approuter` with XSUAA | [approuter/](approuter/) |
| Deployment | MTA (SAP BTP Cloud Foundry), Kubernetes, container image | [mta.yaml](mta.yaml), [k8s/](k8s/), [backend/Dockerfile](backend/Dockerfile) |

More documentation: [uml.md](uml.md) has the class, component, state and sequence diagrams, and
[nafv4.md](nafv4.md) is the NAF v4 architecture description.

---

## Concepts

| Resource | Purpose |
|---|---|
| **Instance** | The flags of one application in one landscape, e.g. `web-shop-dev` and `web-shop-prod`. It has an **environment** (`development`, `test`, `staging`, `production`) and labels. Flags of different instances are independent. Deleting an instance deletes its flags and rules. |
| **Flag** | A name that is unique in its instance (`new-checkout`, `catalog.page-size`), a **type** (`boolean`, `string`, `number`, `json`) and its **variations**: `true`/`false` for boolean flags, 2–20 distinct values for the others. It names a **default variation** (served while enabled when no rule matches) and an **off variation** (served while disabled or archived). Optional: an **expiry date** (a *temporary* flag, e.g. a release toggle), an owner and labels. The service counts the evaluations of every flag. |
| **Rule** | Belongs to one flag and serves one of its variations. Types: **identifiers** (the caller's identifier is listed), **percentage** (a sticky share of identifiers) and **attribute** (an attribute of the caller compared with values). It has a **priority** and can be disabled. The service counts its matches. |

### Flag states

| State | Served | Changes |
|---|---|---|
| `enabled` | The first matching enabled rule, otherwise the default variation | Allowed |
| `disabled` (new flags) | The off variation | Allowed |
| `archived` | The off variation | Refused; *restore* brings the flag back as `disabled` |

Instance, name and type of a flag, and the flag of a rule, cannot be changed after creation. *Copy* takes a flag
with its rules to another instance. The copy starts `disabled`.

### Evaluation

An evaluation takes an instance, a flag name, an **identifier** (user, device, session) and **attributes**
(`plan=gold`, `country=DE`). It returns the variation and the **reason**:

1. Unknown flag → `notFound` (no variation).
2. Archived → the off variation, `archived`.
3. Disabled → the off variation, `off`.
4. Enabled → the rules **by priority** (lowest first, then by creation). The first matching enabled rule wins
   (`rule`, with the rule's id and name).
5. Otherwise → the default variation, `default`.

* **Percentage rules are sticky**: the bucket is `crc32(flagName ":" identifier) % 100`. A user who is in at 10 %
  stays in at 25 %. A caller without an identifier never matches.
* **Attributes**: comparisons ignore case. `in` and `notIn` take several values. `greaterThan` and `lessThan`
  compare numbers when both sides are numbers, otherwise text.
* Evaluations are counted in memory and written to the flags and rules by the housekeeping (and when the process
  ends). Lists and key figures include the counts not yet written.

### Notifications

The service computes the notifications of a caller on every request. They have stable ids, so the UI can keep
their read state:

| Kind | When | Priority |
|---|---|---|
| `flagExpired` | A temporary, not archived flag is past its expiry date | high in production, else medium |
| `flagExpiring` | Its expiry date is within `expiryWarningDays` | low |
| `flagUnused` | An enabled flag was not evaluated for `unusedFlagDays` | low |
| `change` | Other users changed instances, flags or rules in the last 24 hours | low |
| `lockedUser` | A user is locked (administrators only) | high |
| `failedLogins` | Three or more failed logins in 24 hours (administrators only) | medium |

### Search

The central search scores matches in names, ids, descriptions, owners and labels of instances, flags and rules.
Administrators also find users and roles.

---

## Identity and access management

| Mode | When | Login | Tokens |
|---|---|---|---|
| `xsuaa` | An XSUAA binding is present in `VCAP_SERVICES` (SAP BTP) | The approuter | RS256 tokens of XSUAA, scopes `$XSAPPNAME.<Scope>` |
| `jwt` | `authMode: "jwt"` (the default) | Built-in: `POST /auth/login` | HS256 tokens signed with `jwtSecret`, XSUAA-compatible claims |
| `open` | `authMode: "open"` | None (local development only) | – (every request has all scopes) |

### Scopes and roles

| Scope | Grants |
|---|---|
| `Read` | Instances, flags, rules, key figures, notifications, search |
| `Evaluate` | The evaluation API (applications, SDKs, the evaluation console) |
| `Toggle` | Enable, disable, archive and restore flags. Includes `Evaluate` |
| `Configure` | Create, change and delete instances, flags and rules; copy flags; demo content; housekeeping. Includes `Toggle` |
| `Admin` | Users, roles, the audit log |

Every scope includes Read.

| Built-in role (= XSUAA role template) | Scopes | Role collection on BTP |
|---|---|---|
| `Viewer` (default for new users) | Read | `FeatureFlagsViewer` |
| `FlagConsumer` | Read, Evaluate | `FeatureFlagsConsumer` |
| `FlagOperator` | Read, Evaluate, Toggle | `FeatureFlagsOperator` |
| `FlagManager` | Read, Evaluate, Toggle, Configure | `FeatureFlagsManager` |
| `Administrator` | all (cannot be changed) | `FeatureFlagsAdministrator` |

Applications get a client-credentials token on BTP. [xs-security.json](approuter/xs-security.json) grants them the
`Read` and `Evaluate` authorities.

### Login flow (`jwt` mode)

1. On the first start, `admin` is created. Its password comes from `adminPassword`. If that is empty, a generated
   password is logged **once**.
2. `POST /auth/login {username, password, tenant?}` returns `{access_token, token_type, expires_in, scope, user}`.
3. Every REST and OData call then sends `Authorization: Bearer <token>`. Without a token the answer is `401`;
   without the needed scope it is `403`.
4. Passwords are stored as PBKDF2-HMAC-SHA256 hashes. After `maxFailedLogins` failed attempts the account is locked
   for `lockSeconds`.
5. `GET /auth/me`, `PATCH /auth/me` (own profile, including the language), `POST /auth/password`, `POST /auth/logout`.

### Audit log

Logins, users and roles, every create, update and delete, state changes, copies, purges, demo content and
housekeeping are written to the structured log and the persistent audit log. Categories: `security`,
`administration`, `configuration`, `operation` (flag states), `system`. Passwords are never logged.

---

## The Fiori app

**Header** (ShellBar):

* **Central search**: suggestions while typing (instances, flags, rules; users and roles for administrators). A
  suggestion opens its object; Enter lists all hits.
* **Notifications**: the bell shows the number of unread notifications. They are refreshed on the interval of the
  settings. A notification opens its flag, instance or the administration. Read state: per user, in this browser.
* **Help**: a dialog that opens on the topic of the current page: getting started, instances, flags, rules and
  evaluation order, the evaluation API, permissions, header and keyboard, about (with the backend version).
* **User menu** (avatar): profile (name, e-mail, language), **settings** (theme, density, start page, refresh of
  the notifications; previewed before saving and kept in this browser), **language English / German** (saved in the
  profile; the app reloads in it), change password, help and sign-out.

**Pages**:

* *Overview*: 12 key figures (16 for administrators). Each tile leads to its filtered list. The page also shows
  expired flags, recently changed flags, *Create flag*, demo content and housekeeping.
* *Instances*: environments with the share of enabled flags. A row lists the flags of the instance.
* *Flags*: filters for instance, state, type, temporary, expired and never evaluated. Each row has an on/off
  switch. Create, edit, copy, archive or restore, and delete.
* *Flag*: header with state, switch and actions; variations marked as default or off, with the number of rules that
  serve each; a quick test (identifier and attributes); the rules in evaluation order with their own switch.
* *Evaluation*: runs the evaluation API for one flag or all flags of an instance. It shows the variations and
  reasons, the call as `curl`, and the recent evaluations.
* *Administration*: users (create, edit, lock, unlock, delete), roles and the audit log.

Buttons appear only for users who have the scope for them. Before any data is loaded, the login dialog appears
(`jwt` mode). It also offers the language.

> The folders `source/`, `tests/`, `views/`, `docs/`, `build/` and the files `dub.sdl`, `dub.selections.json`,
> `Dockerfile` and `Containerfile` at the root of `feature-flags/` are the previous, single-module version of the
> service. They are no longer built and can be removed.

---

## Internationalization (English, German)

* **UI**: [i18n.properties](frontend/i18n/i18n.properties) (English) and
  [i18n_de.properties](frontend/i18n/i18n_de.properties) (German) have the same keys. The language comes from the
  user's profile, the user menu, or the browser.
* **Backend messages**:
  [messages.d](backend/source/uim/platform/feature_flags/domain/exceptions/messages.d) has every business message,
  notification and change text in English and German. A unit test checks that both catalogs have the same keys.
  Requests are answered in the language of `Accept-Language` or `sap-language`. The CLI takes `--lang=de` or
  follows `LANG`.

---

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | In the process | Tests and throw-away demos |
| `file` | One JSON snapshot (`dataFile`) | Development; shared by server, CLI and GUI |
| `sqlite` / `database` | One SQLite file (`databaseFile`) | Single node, larger data |
| `mongodb` | A MongoDB database (`mongoUri`, `mongoDatabase`), collections `ffl.*` | Several instances, Kubernetes, SAP BTP |

---

## Project layout

```
feature-flags/
├─ mta.yaml                     SAP BTP deployment (backend, approuter, XSUAA, MongoDB, config service)
├─ backend/
│  ├─ dub.sdl                   configurations defaultRun (server), cli, gui, defaultTest
│  ├─ config/default.json       defaults (overridden by FEATURE_FLAGS_* env and VCAP_SERVICES)
│  ├─ source/app.d · cli.d · gui.d
│  ├─ source/uim/platform/feature_flags/
│  │  ├─ domain/                entities (instance, feature flag, rule, user, role, log entry), types (ids, names,
│  │  │                         scopes, time), enumerations, exceptions + EN/DE catalog,
│  │  │                         services (evaluation, roles)
│  │  ├─ ports/                 use cases, repositories, storages, gateways (evaluation counter), services
│  │  │                         (statistics, notifications, search)
│  │  ├─ application/           DTOs, use cases (instances, flags, rules, evaluation, access, housekeeping),
│  │  │                         services (statistics, notifications, search, capabilities, demo data)
│  │  ├─ persistence/           repositories, storages (memory, file, SQLite, MongoDB), mappers, records
│  │  ├─ infrastructure/        configuration, security (JWT, PBKDF2), i18n, logging,
│  │  │                         monitoring (evaluation counter), workers (housekeeping), container
│  │  └─ presentation/          odata (EDM model, engine), http (REST, auth, health), web (/app), cli, gui
│  └─ tests/feature_flags_flows.d   end-to-end flows on every storage
├─ frontend/                    Fiori 3 app: view/, controller/, fragment/, model/, i18n/, localService/, test/
├─ approuter/                   xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
└─ k8s/                         configmap, deployment, service, secret.example
```

---

## Build and run

You need dmd 2.11x or ldc2 1.40+, dub, and libsqlite3 (`libsqlite3-dev`).

### Local development

```bash
cd feature-flags/backend
dub build                                   # → build/uim-feature-flags-platform-service
./build/uim-feature-flags-platform-service
# config/default.json: port 8134, storage file (data/feature-flags.json), authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8134/app/index.html   (sign in as admin; "Create demo content")
# OData:     http://localhost:8134/odata/v4/feature-flags/$metadata
# REST:      http://localhost:8134/api/v1/feature-flags/capabilities
# Health:    http://localhost:8134/health

# without login (development only), in SQLite
FEATURE_FLAGS_AUTH_MODE=open FEATURE_FLAGS_STORAGE=sqlite ./build/uim-feature-flags-platform-service
```

The demo content:

* **Instances**: `web-shop-dev` (development), `web-shop-prod` (production) and `mobile-app` (staging).
* **Flags**: ten of all four types.
  * `new-checkout` with a QA rule; its copy in production starts disabled.
  * `search-engine` (string), `catalog.page-size` (number) and `shipping-options` (JSON).
  * `dark-mode` with a staff rule and a 25 % rollout.
  * `black-friday-banner`, expired three days ago.
  * `legacy-cart`, archived.
  * `onboarding-v2`, which expires in five days.
  * `paywall-variant`, disabled.
* **Rules**: eight, of all three types.
* **Evaluations**: about 170, from simulated users.

### CLI

```bash
dub build --config=cli
./build/uim-feature-flags-cli help
./build/uim-feature-flags-cli seed
./build/uim-feature-flags-cli flags --instance=web-shop-prod
./build/uim-feature-flags-cli evaluate web-shop-prod dark-mode --identifier=ada --attributes=email=ada@example.com
./build/uim-feature-flags-cli disable prod-dark-mode
./build/uim-feature-flags-cli copy dev-search-engine web-shop-prod
./build/uim-feature-flags-cli notifications --lang=de
./build/uim-feature-flags-cli search checkout
./build/uim-feature-flags-cli housekeeping          # writes the evaluation counters
./build/uim-feature-flags-cli list Flags --filter="expired eq true"   # generic entity commands
```

The CLI and the GUI (`dub build --config=gui`, GtkD 3) use the same container and storage as the server.

### Container / Kubernetes / SAP BTP

```bash
# from feature-flags/
docker build -f backend/Dockerfile -t uim-platform/feature-flags .
docker run -p 8134:8134 -e FEATURE_FLAGS_JWT_SECRET=$(openssl rand -base64 48) \
  -e FEATURE_FLAGS_ADMIN_PASSWORD='change me now' -v feature-flags-data:/data uim-platform/feature-flags

cp k8s/secret.example.yaml k8s/secret.yaml   # fill in, never commit
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-feature-flags_2.0.0.mtar
```

On SAP BTP, the XSUAA binding switches the service to `xsuaa` mode. Assign the role collections listed under
[Scopes and roles](#scopes-and-roles).

---

## APIs

### Evaluation API (scope `Evaluate`)

```bash
# every flag of an instance (or only those in "flags")
curl -X POST http://localhost:8134/api/v1/feature-flags/evaluate/web-shop-prod \
  -H 'Authorization: Bearer <token>' -H 'Content-Type: application/json' \
  -d '{"identifier": "ada", "attributes": {"plan": "gold", "country": "DE"}, "flags": ["dark-mode"]}'
# → {"instanceId": …, "identifier": "ada", "results": [{flagName, variation, value, reason, ruleId, ruleName, …}],
#    "values": {"dark-mode": true}}

# one flag
curl 'http://localhost:8134/api/v1/feature-flags/evaluate/web-shop-prod/dark-mode?identifier=ada&attr.plan=gold'
```

`value` is typed: boolean, number or JSON for flags of those types. `maxEvaluationBatch` limits the flags named in one
request.

### OData v4 — `/odata/v4/feature-flags`

* **Entity sets**: `Instances`, `Flags`, `Rules`, `Users`, `Roles`, `LogEntries` (read only), and the singleton
  `Statistics`.
* **Query options**: `$filter`, `$orderby`, `$top`, `$skip`, `$count`, `$search`, `$select` and `$batch`.
  `$metadata` includes Fiori UI annotations.
* **Computed values**: flag counts per instance; `enabled`, `temporary`, `expired`, the instance name, the rule
  count and the evaluations of a flag; the summary and matches of a rule.
* **Unbound actions**:
  * `SetFlagState(id, state)` (Toggle; `enabled`, `disabled`, `archived`, `restore`)
  * `CopyFlag(id, instanceId)` (Configure)
  * `EvaluateFlag(instanceId, flagName, identifier, attributes: Collection(Edm.String) of name=value)` (Evaluate)
  * `RunHousekeeping`, `SeedDemoData` (Configure)
  * `UnlockUser`, `PurgeLogs` (Admin)

### REST — `/api/v1/feature-flags`

| Method | Path | |
|---|---|---|
| GET | `/<resource>[?$filter=…&$orderby=…&$top=…]` | `{count, resources}` |
| GET / POST / PUT / PATCH / DELETE | `/<resource>[/{id}]` | Resources: `instances`, `flags`, `rules`, `users`, `roles`, `logs` (read) |
| GET / POST | `/evaluate/{instance}/{flag}` · `/evaluate/{instance}` | Evaluation API |
| POST | `/flags/{id}/state {state}` · `/flags/{id}/copy {instanceId}` · `/users/{id}/unlock` | |
| GET | `/instances/{id}/flags` · `/flags/{id}/rules` | Children |
| GET | `/notifications` · `/search?q=…&top=…` | Header of the UI, in the caller's language |
| POST | `/housekeeping` · `/logs/purge` · `/demo-data` | |
| GET | `/statistics` · `/capabilities` · `/meta` | |

Errors have the form `{"error": {code, message, requestId, target}}`. The message is in the caller's language.

### Auth and health

`GET /auth/config` (public), `POST /auth/login`, `GET|PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`, and
`GET /health`.

---

## Configuration

Values are applied in this order, each overriding the one before:

1. Built-in defaults.
2. `config/default.json`.
3. `config/<UIM_PROFILE>.json`.
4. `FEATURE_FLAGS_<KEY>` environment variables (`expiryWarningDays` → `FEATURE_FLAGS_EXPIRY_WARNING_DAYS`).
5. `VCAP_SERVICES`: the user-provided service `feature-flags-config`, and the `mongodb` and `xsuaa` bindings.
6. CLI options.

| Key | Default | |
|---|---|---|
| `port` | 8134 | |
| `storage` | `file` | `memory` \| `file` \| `sqlite` (`database`) \| `mongodb` |
| `dataFile` / `databaseFile` | `data/feature-flags.json` / `.db` | |
| `mongoUri` / `mongoDatabase` | `mongodb://127.0.0.1:27017` / `uim_feature_flags` | |
| `authMode` | `jwt` | `open` \| `jwt` (XSUAA is detected) |
| `jwtSecret` | – | ≥ 32 characters; if empty, a random secret is used and tokens end with the process |
| `tokenTtlSeconds` | 3600 | |
| `adminUser` / `adminPassword` | `admin` / – | The first administrator |
| `maxFailedLogins`, `lockSeconds`, `minPasswordLength` | 5, 900, 10 | |
| `expiryWarningDays` | 7 | Notification before a temporary flag expires |
| `unusedFlagDays` | 30 | Notification for enabled flags without evaluations |
| `maxEvaluationBatch` | 200 | Most flags named in one evaluation request |
| `logRetentionDays` | 30 | Audit log |
| `housekeepingIntervalSeconds` | 60 | Evaluation counters and retention; 0 = only on demand |
| `workerTenants` | `["default"]` | Plus every tenant with unwritten evaluations |
| `defaultLanguage` | `en` | `en` \| `de` |
| `frontendDir` | `../frontend` | `""` on BTP (the approuter serves the app) |

`uim-feature-flags-cli config` shows the effective configuration, with secrets masked.

---

## Tests

```bash
cd feature-flags/backend
dub test        # unit tests of every module + tests/feature_flags_flows.d (memory, file, SQLite)
FEATURE_FLAGS_TEST_MONGO_URI=mongodb://localhost:27017 dub test     # also MongoDB
# frontend (served by the backend):
#   http://localhost:8134/app/test/unit/unitTests.qunit.html
#   http://localhost:8134/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

## License

Apache 2.0, see the license of the UIM platform.
