# ABAP Compiler Service

A repository of ABAP programs with a compiler, part of the UIM platform. Programs are written in an ABAP editor in the browser, checked and compiled into intermediate code. Every run is kept as a compilation job with its diagnostics in English or German.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
abap-compiler/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by ABAPCOMPILER_* variables and VCAP_SERVICES)
│   ├── source/uim/platform/abap_compiler/
│   │   ├── domain/          entities, value types, enumerations, compiler pipeline, rules, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories)
│   │   ├── application/     use cases, application services, DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), tenancy, i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows on every storage backend
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
└── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
```

## Features

- **Programs**: reports, includes, module pools, function groups, class pools, interface pools, subroutine pools and type pools. A program has a name (ABAP rules, namespaces like `/UIM/`), title, package and original language. Names are unique per tenant, and new programs start from a template for their type.
- **Compiler pipeline**:
  - The **lexer** handles keywords, literals with `''` escaping, string templates `|…|`, comments and operators.
  - The **parser** handles statements and chained statements (`WRITE: a, b.`).
  - The **semantic analysis** checks block structure (IF/ENDIF, LOOP/ENDLOOP, CLASS/ENDCLASS …), statements outside their block (ELSE, WHEN, CATCH …), duplicate declarations, the introductory statement of the program type and obsolete statements (MOVE, header lines …).
  - The **code generator** writes one intermediate-code line per statement: source line, block depth, keyword and operands.
- **Syntax check and compilation** of stored programs or of ad-hoc source. The diagnostics (`ABAP-L/P/S/W/I…`) come in the caller's language. A program keeps its compile state (not compiled, succeeded, failed) and its last job.
- **Compilation jobs** record status, errors, warnings, tokens, statements, duration and intermediate code. Housekeeping removes them after `jobRetentionDays`.
- **UI**:
  - Overview with key figures, plan quotas, programs that need attention and the latest jobs.
  - Program page with an ABAP code editor (Ctrl+S saves, Ctrl+F2 checks, Ctrl+F3 compiles). A press on a diagnostic jumps to its line.
  - Pages for the intermediate code, the jobs and the attributes, plus an ad-hoc compile dialog.
- **Header**: central search over programs (also their source), jobs, users, roles and tenants. Notifications cover failed compilations, quotas, locked users, failed logins and the changes of others. A help dialog explains each page.
- **User menu**: profile, password change, language switch (en/de), settings (theme, density, start page, notification polling) and sign-out.
- **Identity and access**: built-in login (HS256 JWT, PBKDF2 passwords, lockout after failed attempts) or XSUAA (RS256) behind the approuter. User and role management, plus an audit log.

  | Scope | Allows | Built-in role |
  |---|---|---|
  | Read | read programs, jobs and key figures | Viewer |
  | Compile | syntax checks and compilations (includes Read) | Tester |
  | Develop | create, change and delete programs (includes Compile) | Developer |
  | Admin | users, roles, audit log and tenants | Administrator |
- **Multi tenancy**: every tenant has its own programs, jobs, users and roles. The provider tenant keeps the tenant registry: it onboards tenants (built-in roles and a first administrator), suspends them (no login) and offboards them (all data is removed). Plans limit programs, compilations per day and users:

  | Plan | Programs | Compilations per day | Users |
  |---|---|---|---|
  | free | 25 | 100 | 5 |
  | standard | 1,000 | 5,000 | 100 |
  | enterprise | unlimited | unlimited | unlimited |

  Tenants can override these limits.

## Web console (`/ui`)

A server-rendered console built with tabler.io and htmx, served by the backend itself. It needs no Node build and runs alongside the Fiori app. If no Fiori app is available, `/` redirects to the console.

- **Layout**: a collapsible left sidebar holds the navigation. It shows only the entries the caller's rights allow, and collapses to icons. A collapsible right sidebar holds the context: the caller, their roles and rights, live notifications (htmx, every 60 s) and page help. Both states are kept in `localStorage`. Shortcuts: `Alt+[` and `Alt+]`. On small screens the right sidebar is closed by default.
- **Languages**: English and German. Switch at the top right. The choice is kept in a cookie and in the user's profile. Business messages and diagnostics come from the domain catalog.
- **Pages**: dashboard (KPIs, quotas, recent jobs), programs (filter, search, create), the source editor (save with `Ctrl+S`, indent with `Tab`, syntax check, compile, `.abap` download, attached files), the ad-hoc compiler (result shown inline via htmx), compilation jobs with diagnostics and intermediate code, and file storage.
- **Role and rights management** (Admin): users (roles, language, lock and unlock, password), roles (create, edit, delete, built-in roles protected), and a **rights matrix** where one click grants or revokes a right of a role. Granting adds the implied rights. Revoking also removes the rights that imply it (Develop ⊃ Compile ⊃ Read). The Administrator role keeps every right.
- **Security**: in jwt mode, the console login keeps the token in an HttpOnly, SameSite=Strict cookie. Behind the approuter the `Authorization` header is used instead. Every POST needs the CSRF token (double submit). Pages are sent with `no-store`, `X-Frame-Options: DENY` and `nosniff`.

## File storage

Files are stored per tenant: ABAP sources, transports, specifications, test data and documents. A file can be filed in a virtual folder and linked to a program. Rights: reading and downloading need Read, uploading needs Develop. A file can be deleted by its uploader or by an administrator. Uploads, downloads and deletes are audited. Offboarding a tenant removes its files. Files live in memory with storage `memory`, and otherwise under `fileStorageDir/<tenant>/<id>.bin` with a `.json` metadata file next to it. Each file records its SHA-256 and its MIME type, which comes from the file extension.

## API

REST under `/api/v1/abap` (every call goes through the OData engine, so validation and authorization are the same):

| Method | Path | |
|---|---|---|
| GET/POST/PUT/PATCH/DELETE | `/programs`, `/jobs` (read, delete), `/tenants`, `/users`, `/roles`, `/logs` (read) | `$filter`, `$orderby`, `$top`, `$skip`, `$search` |
| POST | `/compile` | `{sourceCode, programType?, programName?, checkOnly?}` or `{programId}` → job |
| POST | `/programs/{id}/compile`, `/programs/{id}/check` | compile or syntax check a program |
| GET | `/programs/{id}/jobs`, `/programs/{id}/source`, `/jobs/{id}/diagnostics` | |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` | |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta` | |
| GET/POST | `/files[?folder=…]` | list; upload: raw body with `?fileName=…&folder=…&programId=…&description=…` → 201 |
| GET/DELETE | `/files/{id}`, `GET /files/{id}/content` | metadata, delete, download |

OData v4 lives under `/odata/v4/abap`: entity sets Programs, Jobs, Tenants, Users, Roles, LogEntries, the Statistics singleton, and the actions `Compile`, `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`. The `$metadata` includes Fiori UI annotations.

Authentication endpoints: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language comes from `Accept-Language` (en, de), and the tenant from the token.

## Build and run

The upstream uim-framework `~main` currently builds with **dmd** only (ldc2 fails in `uim-framework:core`).

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

ABAPCOMPILER_JWT_SECRET=$(openssl rand -base64 48) ABAPCOMPILER_ADMIN_PASSWORD='change me now' \
  ./build/uim-abap-compiler-platform-service
# UI: http://localhost:8093/app/index.html  (user admin)
# Console: http://localhost:8093/ui        (tabler.io, English/German)

./build/uim-abap-compiler-cli check zhello.abap --lang=de     # exit code 1 on errors
./build/uim-abap-compiler-cli compile zhello.abap --ir
./build/uim-abap-compiler-cli import zhello.abap && ./build/uim-abap-compiler-cli programs
```

With `ABAPCOMPILER_AUTH_MODE=open` the service runs without a login (development only). The OpenUI5 app can also run on its own with `cd frontend && npm install && npm start` (it uses `localService/metadata.xml`). Its QUnit and OPA tests are in `frontend/test/testsuite.qunit.html`. The OPA journey expects the backend in open mode with the demo content.

## Configuration

Settings are applied in this order (later wins): `backend/config/default.json`, then `ABAPCOMPILER_<KEY>` environment variables, then Cloud Foundry `VCAP_SERVICES` (a user-provided service `abap-compiler-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8093 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | open, jwt (built-in login), xsuaa |
| jwtSecret, adminUser, adminPassword | | built-in login: token secret (≥ 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| jobRetentionDays, logRetentionDays | 14, 30 | housekeeping |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |
| webConsole | true | the tabler.io console under `/ui` |
| fileStorageDir, maxFileBytes | data/files, 16777216 | file storage root and the largest file (the limit is 16 MB; `maxRequestBytes` is 24 MB) |

## Deployment

- **SAP BTP / Cloud Foundry**: run `mbt build && cf deploy mta_archives/uim-abap-compiler_3.0.0.mtar`. For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: run `docker build -f backend/Dockerfile -t uim-platform/abap-compiler .`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in, then run `kubectl apply -f k8s/`.

## License

Apache 2.0, see LICENSE.txt.
