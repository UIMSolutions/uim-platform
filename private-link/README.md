# Private Link Service

Private connections from applications on SAP BTP to services in Microsoft Azure, Amazon Web Services and Google Cloud, without the public internet. Part of the UIM platform, modelled on SAP Private Link Service.

A **service instance** stands for one resource of a cloud provider: an Azure SQL server, an AWS endpoint service, a Google Cloud service attachment. A **private endpoint** is the request for a private connection to it. The owner of the resource approves the request with a private IP address, a host name and a port. When the endpoint is ready, applications are **bound** to the instance. A binding hands out the address as credentials.

- **Backend**: D, vibe.d 0.10.7 and uim-framework (hexagonal architecture). It serves REST, OData v4 for SAP Fiori, a built-in JWT login and a CLI.
- **Frontend**: SAP Fiori 3 / OpenUI5 (English and German).
- **Approuter**: XSUAA login and routing on SAP BTP. `mta.yaml` deploys all three modules together.

```
private-link/
├── mta.yaml                 MTA descriptor (backend, approuter, XSUAA, MongoDB, config)
├── backend/                 D / vibe.d service
│   ├── config/default.json  defaults (overridden by PRIVATE_LINK_* variables and VCAP_SERVICES)
│   ├── docs/                connectivity rules and the approval workflow
│   ├── source/uim/platform/private_link/
│   │   ├── domain/          entities, network value types, enumerations, state machine, quotas, messages (en/de)
│   │   ├── ports/           driving ports (use cases, services) and driven ports (repositories, clock)
│   │   ├── application/     use cases, application services (statistics, notifications, search, demo data), DTOs
│   │   ├── persistence/     repositories, mappers, storages (memory, JSON file, SQLite, MongoDB)
│   │   ├── infrastructure/  configuration, security (JWT/XSUAA), i18n, logging, monitoring, workers
│   │   └── presentation/    OData v4, REST, auth and health controllers, Fiori file server, CLI
│   ├── source/app.d         HTTP server (composition root)
│   ├── source/cli.d         command line
│   └── tests/               end-to-end flows
├── frontend/                OpenUI5 app (view, controller, model, fragment, i18n, localService, test)
├── approuter/               @sap/approuter, xs-app.json, xs-security.json (default-env.json is git-ignored)
└── k8s/                     Kubernetes manifests (secret.example.yaml is a template)
```

See [naf.md](naf.md) for the architecture description, [uml.md](uml.md) for the diagrams and [backend/docs/private-link.md](backend/docs/private-link.md) for the connectivity rules.

## Quick start

The upstream uim-framework `~main` currently builds with **dmd** only.

```bash
cd backend
dub build --compiler=dmd                    # HTTP server
dub build --compiler=dmd --config=cli       # command line
dub test  --compiler=dmd                    # unit tests and end-to-end flows

PRIVATE_LINK_JWT_SECRET=$(openssl rand -base64 48) PRIVATE_LINK_ADMIN_PASSWORD='change me now' \
  ./build/uim-private-link-platform-service
# http://localhost:8087/app/index.html  (user admin)
```

Run the dub commands one after the other: parallel builds share the dub cache and get in each other's way. "Create demo content" on the overview adds four sample instances.

With `PRIVATE_LINK_AUTH_MODE=open` the service runs without a login (development only).

```bash
./build/uim-private-link-cli seed
./build/uim-private-link-cli instances
./build/uim-private-link-cli approve pe-media-b --ip=10.30.2.9 --host=media.privatelink.example --port=443
./build/uim-private-link-cli resolve orders-db --lang=de      # exit code 1 without a ready endpoint
./build/uim-private-link-cli bind orders-db billing-service
```

## Features

- **Service instances**: provider (Azure, AWS, Google Cloud), resource ID, region, plan, subaccount and labels. The provider and the resource ID are fixed after creation. The state follows the endpoints. Suspending an instance stops new bindings. An instance with active bindings cannot be deleted.
- **Private endpoints**: request, approve (private IP address, host name, port), reject, and change the state (ready, disconnected, failed). Only private address ranges are accepted. The standard plan allows one endpoint per instance, premium allows several.
- **Bindings**: an application gets the host name, address and port of the ready endpoint as credentials (JSON). An application has at most one active binding per instance. Revoking withdraws the credentials. The housekeeping removes revoked bindings after `bindingRetentionDays`.
- **Header**: central search (instances, endpoints, bindings; users, roles and tenants for administrators), notifications (endpoints waiting for approval, broken endpoints with bindings, suspended instances, quotas, locked users, changes of others) and help for the current page.
- **User menu**: profile, password change, language (English / German), settings (theme, density, start page, notification polling) and sign-out.
- **Administration**: users (create, lock, unlock, roles), roles (scopes), tenants and the audit log.
- **File storage**: upload, list by folder, download, rename, move and delete files per tenant. The metadata (name, folder, type, size, SHA-256, owner, labels) is kept in the document store and the bytes in the file content store (`fileStore`: memory or a directory per tenant under `fileDirectory`). There is a size limit per file (`maxFileBytes`) and per tenant (`maxTenantFileBytes`). Offboarding a tenant removes its files.
- **Web interface (tabler.io + htmx)** under `/ui`, rendered on the server from Diet templates in `backend/views/`. It has a collapsible left navigation (collapses to an icon rail) and a collapsible right side panel (details, account, language, the caller's rights, notifications). Toggle them with the header buttons or Alt+[ and Alt+]. Their state is kept in a cookie, so pages render collapsed from the start. On small screens both panels become overlays. The pages are a dashboard, the connectivity lists, files, users, a roles & rights matrix (htmx checkboxes), the audit log and the profile. The interface is in English and German (EN/DE switch, saved to the profile in jwt mode).

## Permissions

| Scope | Allows | Built-in role |
|---|---|---|
| Read | read instances, endpoints, bindings and key figures; resolve addresses | Viewer |
| Bind | bind applications and revoke bindings (includes Read) | Developer |
| Manage | create and change instances and endpoints, approve, reject, suspend, demo content, housekeeping (includes Bind) | NetworkAdministrator |
| Admin | users, roles, audit log and tenants | Administrator |

File storage: **Read** lists and downloads files. **Bind** uploads files and changes or deletes the caller's own files. **Manage** changes and deletes every file. In the web interface, administrators maintain roles in the rights matrix (implied rights follow automatically) and assign roles to users in the side panel, which also shows each user's effective rights.

The same scopes and roles are defined for XSUAA in `approuter/xs-security.json` (role collections `PrivateLinkViewer`, `PrivateLinkDeveloper`, `PrivateLinkNetworkAdministrator`, `PrivateLinkAdministrator`).

## Multi tenancy

Every tenant has its own instances, endpoints, bindings, users and roles. The tenant comes from the token (the `zid` claim with XSUAA), never from a header or a parameter. The provider tenant (`defaultTenant`) keeps the registry: it onboards tenants with a plan and a first administrator, suspends them (no sign-in, tokens stop working) and offboards them (all data is removed).

| Plan | Service instances | Active bindings | Users |
|---|---|---|---|
| free | 3 | 10 | 5 |
| standard | 100 | 1,000 | 100 |
| enterprise | unlimited | unlimited | unlimited |

The limits can be overridden per tenant. `xs-security.json` keeps `tenant-mode: dedicated`, like the other services of the platform; tenants are separated by the registry of the service.

## Security

- Built-in login: HS256 tokens, PBKDF2 passwords, lockout after failed attempts. On SAP BTP an XSUAA binding switches to XSUAA (RS256) behind the approuter.
- Without `jwtSecret` the service uses a random secret per start: tokens end with the process and do not work across instances. Set the secret (at least 32 characters) and the first administrator's password through the environment or the `private-link-config` service, never in `default.json`.
- Every change is recorded in the audit log.

## API

REST under `/api/v1/private-link`. Every call goes through the OData engine, so validation and authorization are the same. Lists take `$filter`, `$orderby`, `$top`, `$skip` and `$search`.

| Method | Path |
|---|---|
| GET/POST/PUT/PATCH/DELETE | `/service-instances`, `/private-endpoints`, `/service-bindings`, `/tenants`, `/users`, `/roles` |
| GET | `/service-instances/{id}/private-endpoints`, `/service-instances/{id}/service-bindings`, `/service-instances/{id}/resolve` |
| POST | `/service-instances/{id}/suspend`, `/service-instances/{id}/resume` |
| POST | `/private-endpoints/{id}/approve`, `/private-endpoints/{id}/reject`, `/private-endpoints/{id}/status` |
| POST | `/service-bindings/{id}/revoke` |
| GET | `/notifications`, `/search?q=…`, `/statistics`, `/capabilities`, `/meta`, `/logs` |
| POST | `/users/{id}/unlock`, `/housekeeping`, `/logs/purge`, `/demo-data` |

OData v4 under `/odata/v4/private-link`: the sets ServiceInstances, PrivateEndpoints, ServiceBindings, Tenants, Users, Roles and LogEntries, the singleton Statistics and the actions ApproveEndpoint, RejectEndpoint, SetEndpointStatus, SuspendInstance, ResumeInstance, ResolveInstance, RevokeBinding, RunHousekeeping, UnlockUser, PurgeLogs and SeedDemoData.

Files under `/api/v1/private-link/files`: `GET /files[?folder=…]` (with usage), `POST /files` (multipart field `file`, or the raw body with `?name=…&folder=…`), `GET`/`PATCH`/`DELETE /files/{id}`, `GET /files/{id}/content[?inline=true]`. Downloads are attachments unless the type is safe to show inline (never SVG or HTML) and are served with `nosniff` and a sandbox CSP.

Web interface: `/ui` (login `/ui/login`). Sessions use an HttpOnly SameSite=Strict cookie with the token of the built-in login, or the Authorization header behind the approuter. Every POST checks a CSRF token. tabler.io, its icons and htmx are loaded from jsDelivr (allowed by the page CSP). `/` redirects to `/ui`, and the Fiori app stays under `/app`.

Authentication: `GET /auth/config`, `POST /auth/login`, `GET` and `PATCH /auth/me` (profile), `POST /auth/password`, `POST /auth/logout`. Health: `/health`. The language of messages comes from `Accept-Language`.

## Configuration

Later sources win: `backend/config/default.json`, then `PRIVATE_LINK_<KEY>` environment variables (`jwtSecret` → `PRIVATE_LINK_JWT_SECRET`), then `VCAP_SERVICES` (the service `private-link-config`, XSUAA, MongoDB).

| Key | Default | |
|---|---|---|
| port | 8087 | HTTP port |
| storage | file | memory, file (`dataFile`), sqlite (`databaseFile`), mongodb (`mongoUri`, `mongoDatabase`) |
| authMode | jwt | jwt (built-in login) or open; an XSUAA binding has priority |
| jwtSecret, adminUser, adminPassword | | token secret (at least 32 characters) and the first administrator |
| defaultTenant | default | the provider tenant |
| defaultLanguage | en | en or de |
| bindingRetentionDays, logRetentionDays | 30, 30 | housekeeping of revoked bindings and the audit log |
| maxFailedLogins, lockSeconds, minPasswordLength | 5, 900, 10 | login policy |
| frontendDir | ../frontend | serves the Fiori app under `/app` (empty behind the approuter) |
| webPath | /ui | the tabler.io web interface (empty = off) |
| secureCookies | false | mark the web session cookies `Secure` (set behind HTTPS) |
| fileStore, fileDirectory | auto, data/files | file contents: auto (memory with storage memory, else filesystem), memory, filesystem |
| maxFileBytes, maxTenantFileBytes | 4 MiB, 512 MiB | file storage limits (0 = unlimited) |

## Tests

- Backend: `dub test --compiler=dmd` in `backend/` (unit tests and the end-to-end flows in `tests/`, on memory, file and SQLite storage).
- Frontend: `test/unit/unitTests.qunit.html` and `test/integration/opaTests.qunit.html`, served by the running service under `/app/test/…`. The OPA journey needs open mode and the demo content.

## Deployment

- **SAP BTP / Cloud Foundry**: `mbt build && cf deploy mta_archives/uim-private-link_3.0.0.mtar`. Create the MongoDB service first and set the JWT secret (see the comments in `mta.yaml`). For local approuter development, fill in `approuter/default-env.json` (git-ignored) and run `npm start` in `approuter/`.
- **Containers**: `docker build -f backend/Dockerfile -t uim-private-link-platform-service .`. The image uses SQLite on the volume `/data`.
- **Kubernetes**: copy `k8s/secret.example.yaml` to `k8s/secret.yaml`, fill it in and apply the manifests in `k8s/` (not the example).

## License

Apache 2.0, see LICENSE in the repository root.
