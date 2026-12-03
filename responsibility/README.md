# UIM Responsibility Management Service

A service in the style of **SAP BTP Responsibility Management** that answers *"who is responsible for this business
object?"*. You maintain your **organization** (team categories, team types, a team hierarchy, members with RACI roles
and functions) and the **responsibilities** for business object types (contexts, rules and definitions). Applications
then ask for the responsible **agents** of an object, and every determination is logged. The service has a built-in
login (JWT) with users and roles, an audit log, and a UI in English and German.

| Part | Technology | Path |
|---|---|---|
| Backend | D, vibe.d 0.10, uim-framework 26.11.3 (`uim.service`), hexagonal / clean architecture | [backend/](backend/) |
| Frontend | SAP Fiori 3 / OpenUI5 1.120 (English, German) | [frontend/](frontend/) |
| Approuter | `@sap/approuter` with XSUAA | [approuter/](approuter/) |
| Deployment | MTA (SAP BTP Cloud Foundry), Kubernetes, container image | [mta.yaml](mta.yaml), [k8s/](k8s/), [backend/Dockerfile](backend/Dockerfile) |

More documentation: [uml.md](uml.md) has the class, component, state and sequence diagrams, and
[nafv4.md](nafv4.md) is the NAF v4 architecture description.

---

## Concepts

### Organization

| Resource | Purpose |
|---|---|
| **Team category** | A grouping of team types (`Finance`, `Procurement`, `IT`) with a unique code. |
| **Team type** | The kind of a team (`Purchasing group`, `Cost-center team`) in one category. |
| **Team** | A group of people with a team type, an optional **parent team** (the hierarchy has no cycles), a status (`active`, `inactive`, `archived`), a scope (`global`, `regional` + region, `site` + site) and a shared mailbox. Only active teams find agents. Archived teams take no new members. |
| **Team member** | A user in a team with a **RACI role** (`responsible`, `accountable`, `consulted`, `informed`), an optional **function** and a **validity** (`validFrom` … `validTo`, both inclusive dates). A user can hold one role per function in a team. |
| **Member function** | What a member does in the team (`Approver`, `Buyer`, `Dispatcher`). Rules and definitions can ask for functions. |

### Responsibilities

| Resource | Purpose |
|---|---|
| **Responsibility context** | One business object type (`sap.mm.PurchaseOrder`), unique per tenant, with a namespace. Applications determine agents by context id or by object type. |
| **Responsibility rule** | How to find agents, with a **priority** (lower first): `directAssignment` (listed users), `teamBased` (members of a team), `businessRule` (only if a **condition** on the object's attributes matches; then a team or listed users), `hierarchical` (a team, escalating to its parent teams up to `maxLevels`). Team rules can be limited to RACI roles (default: responsible and accountable) and functions. |
| **Responsibility definition** | Binds a rule, or a team directly, to a **scope** (`global`, `regional` with a region, `site` with a site) and a **validity** period, with a priority and functions. |
| **Determination log** | Every determination: object, attributes, caller, status (`success`, `noAgentFound`, `error`), agents, deciding rule, definition and team, evaluated rules, duration and a message, rendered in the reader's language. |

### Agent determination

```
POST /api/v1/responsibility/determine
{ "contextId": "po-approval", "objectId": "4500000123", "attributes": { "region": "EMEA", "amount": 250000 } }
```

1. **Definitions** of the context that apply to the object come first. A definition applies if it is active, valid
   at the time, and its scope matches the object's `region` or `site` attribute. The most specific scope wins (site,
   then regional, then global), then the priority decides. A definition applies its rule (if the rule is active)
   with its team and functions; a definition without a rule takes the members of its team.
2. Then the **active rules not bound by any active definition** run, by priority. A rule used by a definition applies
   only where that definition applies.
3. The **first step that yields agents decides**. Only members who are valid at the time count.
4. A real determination needs the `Determine` scope and is logged. This includes failures (an unknown or inactive
   context, or an object type that does not match), which are logged and then answered with an error. A
   **simulation** (`/simulate`, scope `Read`) evaluates in the same way at any date (`at`) and stores nothing.

Business rule conditions:

```
amount > 100000 and currency in ('EUR', 'USD')
region == 'EMEA' or not urgent == true
supplier startsWith 'SAP' and category contains 'IT'
```

Operators: `==`/`=`, `!=`/`<>`, `<`, `<=`, `>`, `>=`, `in (…)`, `contains`, `startsWith`, joined by `and`/`&&` and
`or`/`||`, and negated by `not`/`!`. Numbers compare numerically; text compares case-insensitively; a missing attribute
counts as `""`. Invalid conditions are rejected when the rule is saved, with the position of the error.

### Business rules (enforced by the use cases, not by the adapters)

* Unique codes for categories, team types and functions, and unique object types for contexts (case-insensitive).
* References must exist: the team type of a team, the parent team, the function of a member, the team and functions of
  a rule, the rule and team of a definition. A definition's rule must belong to the definition's context.
* Some attributes cannot be changed after creation: `teamId` of a member, `contextId` of rules and definitions. The team
  status changes only through *SetTeamStatus*.
* Some objects cannot be deleted while they are in use:
  * a category or team type used by teams;
  * a team with sub-teams, or a team used by rules or definitions (deleting a team removes its members);
  * a function used by members, rules or definitions;
  * a context with rules or definitions;
  * a rule used by definitions.
* Rule validation: a direct assignment needs agents; team based and hierarchical rules need a team; a business rule
  needs a valid condition. Regional and site scopes need their value. A validity period cannot end before it starts.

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
| `Read` | Read teams, members, responsibilities, the determination log and the KPIs; **simulate** determinations |
| `Determine` | Determine agents (for applications and technical users); every determination is logged |
| `Maintain` | Team categories, team types, teams (with their status), members and functions |
| `Configure` | Contexts, rules and definitions; housekeeping and demo content. Includes `Maintain` |
| `Admin` | Users, roles, the audit log; deleting and purging the determination log |

Every scope includes Read, and Configure includes Maintain.

| Built-in role (= XSUAA role template) | Scopes |
|---|---|
| `Viewer` (default for new users) | Read |
| `Determiner` | Read, Determine |
| `TeamManager` | Read, Maintain |
| `ResponsibilityManager` | Read, Determine, Maintain, Configure |
| `Administrator` | all (cannot be changed) |

You can add your own roles in *Administration → Roles*. Built-in roles cannot be deleted. There is always at least one
unlocked administrator: the last one cannot be deleted, locked or lose the Admin scope, either directly or by changing a
role.

### Login flow (`jwt` mode)

1. On the first start, `admin` is created. Its password comes from `adminPassword`; if that is empty, a generated
   password is logged **once**.
2. `POST /auth/login {username, password, tenant?}` returns `{access_token, token_type, expires_in, scope, user}`. The
   endpoint also accepts `application/x-www-form-urlencoded`.
3. Every REST and OData call then sends `Authorization: Bearer <token>`. Without a token the answer is `401`; without
   the needed scope it is `403`.
4. Passwords are stored as PBKDF2-HMAC-SHA256 hashes (120 000 iterations, salted, compared in constant time).
   Unknown users and wrong passwords get the same answer. After `maxFailedLogins` failed attempts the account is
   locked for `lockSeconds`.
5. `GET /auth/me` returns the caller, `PATCH /auth/me` changes your own profile, `POST /auth/password` changes your
   own password, and `POST /auth/logout` ends the session (tokens are stateless).

In the Fiori app the login dialog appears before any data is loaded, and the token is kept per browser tab. The user
menu offers *Edit Profile*, *Change Password* and *Sign Out*. Buttons are shown only when you have the scope for them.

### Audit log

Every change is written to the structured log and to the persistent audit log: logins, users and roles, every create,
update and delete, status changes, determinations, purges and housekeeping. Entries carry ids, states and the names of
changed fields, never passwords or tokens. Each entry has a category (`security`, `administration`, `organization`,
`configuration`, `determination`, `system`) and a severity. A determination without an agent, and an expired
membership or definition, are warnings. Entries older than `logRetentionDays` are purged by the housekeeping worker.

---

## Internationalization (English, German)

* **UI**: [frontend/i18n/i18n.properties](frontend/i18n/i18n.properties) (English) and
  [i18n_de.properties](frontend/i18n/i18n_de.properties) (German) have the same keys, and every enum value is
  translated (`enum_*`). The language comes from the user's profile, the EN/DE switch in the shell bar, or the browser.
* **Backend messages**:
  [domain/exceptions/messages.d](backend/source/uim/platform/responsibility/domain/exceptions/messages.d) holds a
  catalog of every business message, condition-syntax error and determination message in English and German. A unit
  test checks that both catalogs have the same keys. Each request is answered in the language of its `Accept-Language`
  header or its `sap-language` parameter. The determination log stores a message key with its arguments, so the same
  entry reads in German for a German user and in English for an English one. The CLI takes `--lang=de` or follows
  `LANG`.

---

## Storage

| `storage` | Where | Use |
|---|---|---|
| `memory` | In the process | Tests and throw-away demos |
| `file` | One JSON snapshot (`dataFile`), written once per batch | Development; shared by server, CLI and GUI |
| `sqlite` / `database` | One SQLite file (`databaseFile`), WAL, one transaction per batch | Single node, larger data |
| `mongodb` | A MongoDB database (`mongoUri`, `mongoDatabase`), collections `rsp.*` | Several instances, Kubernetes, SAP BTP |

A bound MongoDB service in `VCAP_SERVICES` (`uri`, `url` or `connectionString`) takes precedence over `mongoUri`.

---

## Project layout

```
responsibility/
├─ mta.yaml                     SAP BTP deployment (backend, approuter, XSUAA, MongoDB, config service)
├─ backend/
│  ├─ dub.sdl                   configurations defaultRun (server), cli, gui, defaultTest
│  ├─ config/default.json       defaults (overridden by RESPONSIBILITY_* env and VCAP_SERVICES)
│  ├─ source/app.d · cli.d · gui.d
│  ├─ source/uim/platform/responsibility/
│  │  ├─ domain/                entities, types (ids, names, scopes, time), enumerations, exceptions + EN/DE catalog,
│  │  │                         services (determination, expressions, hierarchy, roles)
│  │  ├─ ports/                 use cases, repositories, storages (unit of work), gateways, messaging, services
│  │  ├─ application/           DTOs, use cases (organization, configuration, determination, access, housekeeping),
│  │  │                         services (statistics, capabilities, demo data, support)
│  │  ├─ persistence/           repositories, storages (memory, file, SQLite, MongoDB), mappers, records
│  │  ├─ infrastructure/        configuration, security (JWT, PBKDF2), i18n, logging, monitoring, workers, container
│  │  └─ presentation/          odata (EDM model, engine), http (REST, auth, health), web (/app), cli, gui
│  └─ tests/responsibility_flows.d   end-to-end flows on every storage
├─ frontend/                    Fiori 3 app: view/, controller/, fragment/, model/, i18n/, localService/, test/
├─ approuter/                   xs-app.json, xs-security.json, default-env.json (local only, git-ignored)
└─ k8s/                         configmap, deployment (+PVC), service, secret.example
```

---

## Build and run

You need dmd 2.11x or ldc2 1.40+, dub, and libsqlite3 (`libsqlite3-dev`).

### Local development

```bash
cd responsibility/backend
dub build                                   # → build/uim-responsibility-platform-service
./build/uim-responsibility-platform-service
# config/default.json: port 8118, storage file (data/responsibility.json), authMode jwt
# first start: the log shows the generated password of "admin" once
# Fiori app: http://localhost:8118/app/index.html   (sign in as admin; "Create demo content")
# OData:     http://localhost:8118/odata/v4/responsibility/$metadata
# REST:      http://localhost:8118/api/v1/responsibility/capabilities
# Health:    http://localhost:8118/health

# without login (development only), in SQLite
RESPONSIBILITY_AUTH_MODE=open RESPONSIBILITY_STORAGE=sqlite ./build/uim-responsibility-platform-service

# MongoDB
RESPONSIBILITY_STORAGE=mongodb RESPONSIBILITY_MONGO_URI=mongodb://localhost:27017 ./build/uim-responsibility-platform-service
```

The demo content is a small finance, procurement and IT organization, with three contexts: purchase order approval,
supplier invoice verification and IT incident dispatching. It includes regional definitions (EMEA and APJ buyers), a
business rule for large orders, a hierarchical rule that escalates within accounts payable, a direct fallback and five
logged determinations. One of these finds no agent, because no definition covers its site.

### CLI

```bash
dub build --config=cli
./build/uim-responsibility-cli help
./build/uim-responsibility-cli seed
./build/uim-responsibility-cli teams
./build/uim-responsibility-cli members --team=buyers-emea
./build/uim-responsibility-cli add-member buyers-emea eva@example.com --role=responsible --function=buyer --valid-to=2027-06-30
./build/uim-responsibility-cli rules --context=po-approval
./build/uim-responsibility-cli determine po-approval --object=4500000123 --attributes='{"region":"EMEA","amount":250000}'
./build/uim-responsibility-cli simulate sap.mm.PurchaseOrder --attributes='{"region":"APJ"}' --at=2027-01-15
./build/uim-responsibility-cli determinations --status=noAgentFound
./build/uim-responsibility-cli team-status buyers-apj inactive
./build/uim-responsibility-cli logs --severity=warning --lang=de
./build/uim-responsibility-cli passwd admin 'new password 1'
./build/uim-responsibility-cli list Definitions --filter="scope eq 'regional'"     # generic entity commands
```

`determine` exits with code 3 when no agent is found, so scripts can react. The CLI and the GUI
(`dub build --config=gui`, GtkD 3) use the same container and storage as the server. With the `file` and `sqlite`
storages they share data with a running server.

### Container / Kubernetes / SAP BTP

```bash
# from responsibility/
docker build -f backend/Dockerfile -t uim-platform/responsibility .
docker run -p 8118:8118 -e RESPONSIBILITY_JWT_SECRET=$(openssl rand -base64 48) \
  -e RESPONSIBILITY_ADMIN_PASSWORD='change me now' -v responsibility-data:/data uim-platform/responsibility

cp k8s/secret.example.yaml k8s/secret.yaml   # fill in, never commit
kubectl apply -f k8s/

mbt build && cf deploy mta_archives/uim-responsibility_2.0.0.mtar
```

On SAP BTP the XSUAA binding switches the service to `xsuaa` mode. Assign the role collections
`ResponsibilityViewer`, `ResponsibilityDeterminer`, `ResponsibilityTeamManager`, `ResponsibilityManager` and
`ResponsibilityAdministrator`.

---

## APIs

### OData v4 — `/odata/v4/responsibility`

Entity sets: `Categories`, `TeamTypes`, `Teams`, `Members`, `Functions`, `Contexts`, `Rules`, `Definitions`,
`DeterminationLogs` (read and delete), `Users`, `Roles`, `LogEntries` (read only) and `Statistics` (singleton). Query
options: `$filter`, `$orderby`, `$top`, `$skip`, `$count`, `$search` and `$select`; `$batch` is supported.
`$metadata` includes Fiori UI annotations.

Unbound actions: `SetTeamStatus`, `SetRuleStatus`, `DetermineAgents`, `SimulateDetermination`,
`PurgeDeterminationLogs`, `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`.

### REST — `/api/v1/responsibility`

| Method | Path | |
|---|---|---|
| GET | `/<resource>[?$filter=…&$orderby=…&$top=…]` | `{count, resources}` |
| GET / POST / PUT / PATCH / DELETE | `/<resource>[/{id}]` | Resources: `categories`, `teamtypes`, `teams`, `members`, `functions`, `contexts`, `rules`, `definitions`, `determinations` (read, delete), `users`, `roles`, `logs` (read) |
| POST | `/determine` `{contextId \| objectType, objectId, callerApp?, attributes?, roles?}` | → 201, the log entry |
| POST | `/simulate` `{contextId \| objectType, objectId?, attributes?, roles?, at?}` | Nothing is stored |
| POST | `/teams/{id}/status {status}` · `/rules/{id}/status {status}` | |
| POST | `/users/{id}/unlock` | |
| GET | `/teams/{id}/members` · `subteams`, `/categories/{id}/teamtypes`, `/contexts/{id}/rules` · `definitions` · `determinations` | Children |
| POST | `/housekeeping` · `/logs/purge` · `/determinations/purge` · `/demo-data` | |
| GET | `/statistics` · `/capabilities` · `/meta` | |

`attributes` may be a JSON object or a JSON text; `roles` may be an array or a comma-separated text. Errors have the
form `{"error": {code, message, requestId, target}}` with the status 400, 401, 403, 404, 409, 413, 422 or 500. The
message is in the caller's language.

### Auth and health

`GET /auth/config` (public), `POST /auth/login`, `GET|PATCH /auth/me`, `POST /auth/password`, `POST /auth/logout`, and
`GET /health` (also `/api/v1/health`, with the housekeeping metrics).

---

## Configuration

Values are applied in this order, each overriding the one before: built-in defaults, then `config/default.json`, then
`config/<UIM_PROFILE>.json`, then `RESPONSIBILITY_<KEY>` environment variables, then `VCAP_SERVICES` (the
user-provided service `responsibility-config`, and the `mongodb` and `xsuaa` bindings), then CLI options.

| Key (env) | Default | |
|---|---|---|
| `port` (`RESPONSIBILITY_PORT`) | 8118 | |
| `storage` | `file` | `memory` \| `file` \| `sqlite` (`database`) \| `mongodb` |
| `dataFile` / `databaseFile` | `data/responsibility.json` / `.db` | |
| `mongoUri` / `mongoDatabase` | `mongodb://127.0.0.1:27017` / `uim_responsibility` | |
| `authMode` | `jwt` | `open` \| `jwt` (XSUAA is detected) |
| `jwtSecret` (`RESPONSIBILITY_JWT_SECRET`) | – | ≥ 32 characters; if empty, a random secret is used and tokens end with the process |
| `tokenTtlSeconds` | 3600 | |
| `adminUser` / `adminPassword` | `admin` / – | The first administrator |
| `passwordIterations`, `maxFailedLogins`, `lockSeconds`, `minPasswordLength` | 120000, 5, 900, 10 | |
| `maxRequestBytes` | 1 MiB | |
| `logRetentionDays` | 30 | Audit log |
| `determinationRetentionDays` | 90 | Determination log |
| `memberRetentionDays` | 365 | Memberships that expired longer ago are deleted |
| `housekeepingIntervalSeconds` | 300 | 0 = only on demand. The housekeeping also sets expired definitions to `inactive` |
| `workerTenants` | `["default"]` | |
| `defaultLanguage` | `en` | `en` \| `de` |
| `frontendDir` | `../frontend` | `""` on BTP (the approuter serves the app) |

`uim-responsibility-cli config` shows the effective configuration with secrets masked.

---

## Tests

```bash
cd responsibility/backend
dub test        # unit tests of every module + tests/responsibility_flows.d (memory, file, SQLite)
RESPONSIBILITY_TEST_MONGO_URI=mongodb://localhost:27017 dub test     # also MongoDB
# frontend (served by the backend):
#   http://localhost:8118/app/test/unit/unitTests.qunit.html
#   http://localhost:8118/app/test/integration/opaTests.qunit.html   (authMode open, demo content)
```

## License

Apache 2.0 — © 2018-2026 Ozan Nurettin Süel (UI-Manufaktur UG *R.I.P*)
