# Datasphere Composer Service

A service of the UIM platform that builds **unified customer profiles**. Data providers (source systems such as SAP S/4HANA Cloud or a web shop) deliver data products with source records. Attribute mappings bring the records into the shape of the profile. Unification rules decide which records belong to the same customer. A composition run merges them into one golden record per customer.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```text
datasphere-composer/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by DATASPHERE_COMPOSER_* variables and VCAP_SERVICES)
│   ├── docs/                the composition pipeline and the check
│   ├── source/uim/platform/datasphere_composer/
│   │   ├── domain/          entities, value types, enumerations, checker, unifier, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, clock)
│   │   ├── application/     use cases, application services, DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
├── k8s/                     Kubernetes manifests
└── source/, dub.sdl         the previous package, not used by backend/
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/compositions.md](backend/docs/compositions.md) for the pipeline and the check.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

DATASPHERE_COMPOSER_JWT_SECRET=$(openssl rand -base64 48) DATASPHERE_COMPOSER_ADMIN_PASSWORD='change me now' \
  ./build/uim-datasphere-composer-platform-service
# http://localhost:8099/ui              (web UI, user admin)
# http://localhost:8099/app/index.html  (Fiori app)
```

Run the dub commands one after the other, because parallel builds share the dub cache and interfere with each other. To try the service, use "Create demo content" on the overview. It adds three providers, three data products, three rules, nine records and a first run that composes five profiles.

With `DATASPHERE_COMPOSER_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-datasphere-composer-cli seed
./build/uim-datasphere-composer-cli check --lang=de              # exit code 1 on errors
./build/uim-datasphere-composer-cli ingest bp customers.json --key=id
./build/uim-datasphere-composer-cli compose --name="Nightly"
./build/uim-datasphere-composer-cli profiles --top=20
```

## Features

- **Catalog**: data providers (system type, status, connection URL, region) and their data products (namespace, schema version, schema of typed attributes). Only enabled data products of active providers take part in a run.
- **Source configuration** per data product: a quality rank (critical … minimal), a timestamp field and format, identifier mappings and rules that do not apply to it.
- **Attribute mappings** onto the 13 profile attributes (external ID, names, e-mail, phone, address, country, birth date, company), with transformations (trim, upper, lower, digits, prefix, suffix, toNumber, toDate …). Several mappings onto one attribute are joined in their sort order.
- **Source records**: ingested as JSON (up to 10,000 per call). A record with a known external ID is replaced.
- **Unification rules** in the order of their priority. A deterministic rule matches equal normalized values. A probabilistic rule matches when the Levenshtein similarity reaches the match threshold. A `unique` or `preventMerge` rule refuses a merge.
- **Check**: lists what keeps data products out of a run, such as an inactive provider, a missing configuration, no mappings or rule identifiers that no source supplies. Each finding leads to its object.
- **Runs** replace the profiles of the tenant. Each run records its figures (records, profiles, matches, prevented merges, merge rate), its findings and its log.
- **Profiles**: the golden record and the source records it was composed from.
- **Header**: central search, notifications and help for the current page. Notifications report failed runs, profiles that are outdated by later changes, missing runs, quotas, changes of others, locked users and failed logins.
- **Web UI** (`/ui`, tabler.io + htmx, server-rendered Diet templates from `backend/views/`):
  - a **left sidebar** with the navigation. It collapses to icons on the desktop and slides in on small screens.
  - a **right sidebar** with details: who is signed in, the tenant, rights and notifications, plus details of the selected file or user. It collapses on the desktop and slides in on small screens.
  - The collapsed state is remembered in the browser. The keys `[` and `]` toggle the sidebars; Escape closes the slide-ins.
  - **English and German**. The language comes from the EN/DE switch (stored in a cookie and in the user's profile), the user's profile or `Accept-Language`.
  - pages: overview, file storage, users, and roles & rights. Light and dark theme.
- **File storage**: upload, download, rename, move between folders, describe and delete files. Files can be searched and filtered by folder.
  - The metadata is kept in the document store, the content in memory or the file system (`fileDir`).
  - A SHA-256 checksum is checked on every download.
  - Limits: a maximum size per file and an optional quota per tenant. Offboarding a tenant removes its files.
- **Role and right management**: a matrix of roles × rights. Switching a right adds the rights it includes and removes those that depend on it. The Administrator role keeps every right. In the web UI, changed rights apply at once; the APIs pick them up with the next token.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.

## Permissions

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read providers, data products, rules, runs, profiles, files and key figures | Viewer |
| Compose | check the composition and start runs (includes Read) | Operator |
| Configure | maintain providers, data products, configurations, mappings, rules and records; upload, change and delete files; demo content, housekeeping (includes Compose) | Modeler |
| Admin | users, roles, audit log and tenants | Administrator |

Administrators can define their own roles from these scopes, as rights, in the web UI under *Roles & rights* or via REST `/roles`. `GET /rights` lists the rights with their labels and descriptions in the caller's language.

## Multi tenancy

Every tenant has its own providers, data products, rules, records, profiles, runs, users and roles. The tenant comes from the token, never from a header or a parameter. The provider tenant (`defaultTenant`) keeps the registry. There, administrators onboard tenants with a plan and a first administrator. They can suspend a tenant, which stops sign-in and makes its tokens stop working. Offboarding a tenant removes all its data.

| Plan | Data products | Runs per day | Users |
|---|---|---|---|
| free | 5 | 20 | 5 |
| standard | 200 | 1,000 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords and a lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- Every change is recorded in the audit log. A tenant cannot see the data of another tenant.
- Records are personal data: grant Read only to those who may see customer data, and use housekeeping and the retention settings.

## API

REST under `/api/v1/datasphere-composer`. Every call goes through the OData engine, so validation and authorization are the same. Lists take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path |
|---|---|
| GET/POST/PUT/PATCH/DELETE | `/providers`, `/data-products`, `/unification-rules`, `/source-configs`, `/attribute-mappings`, `/source-records`, `/tenants`, `/users`, `/roles` |
| GET/DELETE | `/composition-runs`, `/customer-profiles` (made by runs) |
| GET | `/providers/{id}/data-products`, `/data-products/{id}/source-configs`, `/data-products/{id}/source-records`, `/source-configs/{id}/attribute-mappings` |
| GET | `/check?dataProductIds=a,b` (the findings in the language of the caller) |
| POST | `/composition-runs` (start a run: `name`, `description`, `dataProductIds`), `/data-products/{id}/ingest` (`records` as a JSON list, `externalIdAttribute`) |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta`, `/logs` |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` |
| GET | `/rights` (the rights with label, description and what they include) |
| GET/POST | `/files[?folder=…&q=…]` (list with usage; upload as `multipart/form-data` with a `file` part, or as the raw body with `?name=…&folder=…`), `/files/folders` |
| GET/PATCH/DELETE | `/files/{id}` (metadata: `name`, `folder`, `description`), GET `/files/{id}/content[?inline=true]` |

OData v4 under `/odata/v4/datasphere-composer` offers:

- the sets Providers, Products, Rules, Configs, Mappings, Records, Profiles, Runs, Tenants, Users, Roles and LogEntries;
- the singleton Statistics;
- the actions CheckComposition, StartRun, IngestRecords, RunHousekeeping, UnlockUser, PurgeLogs and SeedDemoData.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win:

1. `backend/config/default.json`
2. `DATASPHERE_COMPOSER_<KEY>` environment variables (`jwtSecret` → `DATASPHERE_COMPOSER_JWT_SECRET`)
3. `VCAP_SERVICES`: the service `datasphere-composer-config`, XSUAA and MongoDB

| Key | Default | |
|---|---|---|
| port | 8099 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| secretKey, secretKeyFile | , data/datasphere-composer.key | key of the cipher for secrets at rest (no composer object stores a secret today) |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| runRetentionDays, logRetentionDays | 90, 30 | housekeeping; the latest successful run is kept |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |
| webEnabled | true | the web UI under `/ui` (`/` redirects to it) |
| fileStorage, fileDir | auto, data/files | content of the files: memory, filesystem, or auto (memory with storage `memory`, otherwise filesystem) |
| maxFileBytes, fileQuotaBytes | 26214400, 0 | largest file; total size of all files per tenant (0 = unlimited) |

## Tests

- Backend: `dub test --compiler=dmd` in `backend/`.
- Frontend: open `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html` on the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: create the MongoDB service first (see the comments in `mta.yaml`), then run `mbt build && cf deploy mta_archives/uim-datasphere-composer_3.0.0.mtar`. For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f Containerfile -t uim-platform/datasphere-composer .`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see LICENSE.txt.
