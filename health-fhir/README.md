# Health FHIR Service

A service for patients and their clinical records, part of the UIM platform. It keeps patients, encounters, conditions, observations and prescriptions together with the master data (practitioners, organizations, medications) and offers them as **HL7 FHIR R4** resources, as OData v4 for SAP Fiori and as REST.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves FHIR R4, REST, OData v4, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German), plus a server-rendered **web console** under `/ui` (tabler.io + htmx, English and German) with collapsible left and right sidebars.
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

> This is no certified medical device. Use invented data for tests and demonstrations; the demo data (Mustermann & Co., example.org) is fictitious.

```
health-fhir/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by HEALTHFHIR_* variables and VCAP_SERVICES)
│   ├── views/               Diet templates of the web console (compiled into the binary)
│   ├── docs/fhir.md         the FHIR R4 API: resources, mapping, search, limits
│   ├── source/uim/platform/health_fhir/
│   │   ├── domain/          entities, value types, FHIR code systems, rules, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, clock)
│   │   ├── application/     use cases, FHIR mapping and search, notifications, search, statistics, demo data
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA, tenancy), i18n, logging, monitoring, workers
│   │   └── presentation/    FHIR, OData v4, REST, auth and health controllers, web console, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
├── k8s/, Dockerfile         container deployment
└── source/, dub.sdl         the previous package (not used by the modules above)
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/fhir.md](backend/docs/fhir.md) for the FHIR API.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

HEALTHFHIR_JWT_SECRET=$(openssl rand -base64 48) HEALTHFHIR_ADMIN_PASSWORD='change me now' \
  ./build/uim-health-fhir-platform-service
# http://localhost:8097/app/index.html  (Fiori app, user admin)
# http://localhost:8097/ui              (web console)
```

Run the dub commands one after the other: parallel builds share the dub cache and get in each other's way. "Create demo data" on the overview adds invented patients with their records.

With `HEALTHFHIR_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-health-fhir-cli seed
./build/uim-health-fhir-cli patients --lang=de
./build/uim-health-fhir-cli fhir Patient/erika
./build/uim-health-fhir-cli fhir Observation "patient=john&code=2823-3"
./build/uim-health-fhir-cli import bundle.json          # a resource or a Bundle
./build/uim-health-fhir-cli notifications --lang=de
```

## Features

- **Patients** with name, gender, birth date, identifier, contact data, general practitioner and organization.
- **Clinical records** of a patient: encounters, conditions, observations (number with unit or text result; abnormal by interpretation or reference range, critical with HH, LL, AA) and prescriptions (MedicationRequest).
- **Master data**: practitioners, organizations (also as part of another) and medications (code, dose form, lot, expiry).
- **FHIR R4 API** under `/fhir/R4`: read, search, create, update, delete and `Patient/{id}/$everything`. Elements the service does not map are kept in the stored resource.
- **Overview**: key figures that lead to the filtered lists, the quotas of the plan, abnormal results and open encounters.
- **Header**: central search, notifications (critical results, expired medications, quotas, suspended tenants, locked users, failed sign-ins, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.
- **Administration**: users, roles, the audit log and — in the provider tenant — the tenants.
- **File storage**: findings, letters, lab reports, images (also DICOM) and FHIR/CDA documents per tenant, optionally assigned to a patient and filed in folders. SHA-256 checksum, MIME type from the extension, at most `maxFileBytes` per file. Uploads, downloads and deletions are audited (category `files`). Stored on the filesystem (`fileStorageDir/<tenant>/<id>.bin` + `.json`), in memory with storage `memory`; offboarding a tenant removes its files.
- **Web console** (`/ui`): dashboard, patients (live search, create, activate/deactivate, delete), the record of a patient (encounters, conditions, observations, prescriptions, documents with upload), encounter and observation lists (open / abnormal / critical), master data, the file storage, users, roles, a **rights matrix** (click a cell to grant or revoke a scope of a role) and the audit log.
  - Collapsible **left sidebar** (navigation; only the pages the user may open) and collapsible **right sidebar** (the user, roles and rights, notifications, help of the page). The state is kept in the browser; shortcuts Alt+[ and Alt+], `/` focuses the search.
  - **English and German**: language menu in the header (cookie; also stored in the profile of the built-in login).
  - Built-in login with the token in an HttpOnly cookie, CSRF protection on every change; the rights come from the roles at every request, so a revoked role or a locked user takes effect at once.

## Permissions

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read patients, records, documents, master data, key figures and notifications | Viewer |
| Write | create and change patients and their records, upload documents (includes Read) | Clinician |
| Manage | maintain the master data, delete resources and any document, demo data, housekeeping (includes Write) | DataSteward |
| Admin | users, roles, audit log and tenants | Administrator |

The UI shows only what the scopes of the user allow; the backend checks every request again. A document may be deleted by its uploader (Write) or by a user with Manage. Roles and their scopes are maintained in the Fiori app, over the API or in the rights matrix of the web console; granting a scope also grants the scopes it implies, revoking one also revokes those that imply it.

## Multi tenancy

Every tenant has its own patients, records, master data, users and roles; nothing is shared between tenants. The tenant comes from the token, never from a header or a parameter (except in open mode). The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a plan and a first administrator, suspends them (no sign-in, the APIs answer 403) and offboards them (all data is removed).

| Plan | Patients | Clinical records | Users |
|---|---|---|---|
| free | 100 | 1,000 | 5 |
| standard | 10,000 | 500,000 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant.

## Security and data protection

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- The FHIR API needs a login like the other APIs; only `/fhir/R4/metadata` and `/health` are public.
- Every change is recorded in the audit log (category clinical, masterData, files, administration, security, system). The service log contains no patient names. Reads are not audited, except downloads of documents.
- Deleting needs the Manage permission; resources that are still referenced cannot be deleted.

## API

| API | Root | |
|---|---|---|
| FHIR R4 | `/fhir/R4` | see [backend/docs/fhir.md](backend/docs/fhir.md) |
| OData v4 | `/odata/v4/health-fhir` | sets Patients, Practitioners, Organizations, Encounters, Conditions, Observations, Medications, MedicationRequests, Tenants, Users, Roles, LogEntries; singleton Statistics; actions RunHousekeeping, UnlockUser, PurgeLogs, SeedDemoData |
| REST | `/api/v1/health-fhir` | `/patients`, `/practitioners`, `/organizations`, `/encounters`, `/conditions`, `/observations`, `/medications`, `/medication-requests`, `/tenants`, `/users`, `/roles`, `/logs`; `/patients/{id}/encounters` (and `conditions`, `observations`, `medication-requests`); `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta`; POST `/demo-data`, `/housekeeping`, `/logs/purge`, `/users/{id}/unlock`; file storage: GET `/files[?folder=…&patientId=…]`, POST `/files?fileName=…&folder=…&patientId=…&description=…` (raw body), GET `/files/{id}`, `/files/{id}/content`, DELETE `/files/{id}`, GET `/patients/{id}/files` |
| Web console | `/ui` | server-rendered pages (tabler.io, htmx); see Features |

Lists of OData and REST take `$filter`, `$orderby`, `$top`, `$skip` and `$search`. Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win: `backend/config/default.json`, then `HEALTHFHIR_<KEY>` environment variables (`jwtSecret` → `HEALTHFHIR_JWT_SECRET`), then `VCAP_SERVICES` (the service `health-fhir-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8097 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| fhirPath, odataPath, apiPath | /fhir/R4, /odata/v4/health-fhir, /api/v1 | roots of the APIs |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| logRetentionDays | 30 | housekeeping of the audit log |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |
| webConsole | true | the web console under `/ui` (`/` opens it when there is no Fiori app) |
| fileStorageDir | data/files | root of the file storage (one directory per tenant; storage `memory`: in memory). On Cloud Foundry the filesystem is not persistent: mount a volume or keep documents elsewhere |
| maxFileBytes | 16777216 | largest document (at most 32 MiB) |

## Tests

- Backend: `dub test --compiler=dmd` in `backend/`.
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo data.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-health-fhir_3.0.0.mtar`. Create the MongoDB service first (see the comments in `mta.yaml`). For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f backend/Dockerfile -t uim-platform/health-fhir .`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see LICENSE.txt.
