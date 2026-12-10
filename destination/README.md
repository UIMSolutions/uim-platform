# Destination Service

A destination service in the style of SAP BTP for the UIM platform. It keeps
the connection details of remote systems (URL, proxy, authentication,
credentials, certificates) in one place. Applications look a destination up by
name and get its configuration with the fragments merged in, the secrets
decrypted, ready-to-use auth tokens and the certificates.

- **Backend**: D, uim-framework 26.12.1 and vibe.d 0.10.7. Hexagonal architecture, REST and OData V4.
- **Frontend**: SAP Fiori 3 / OpenUI5 1.120, English and German.
- **Approuter**: SAP BTP / Cloud Foundry (XSUAA), deployed with `mta.yaml`, or Kubernetes (`k8s/`).

## Features

- **Destinations**:
  - Types: HTTP, RFC, MAIL, LDAP, TCP.
  - Proxies: Internet, OnPremise (location id), PrivateLink.
  - Eleven authentication types: Basic, the OAuth2 flows, client certificate, principal propagation, SAML.
  - Additional `name=value` properties.
  - Level: subaccount or service instance. An instance destination wins over the subaccount one with the same name.
  - Status: active or inactive.
- **Fragments**: reusable values (credentials of a landscape, a language) that the find API merges into a destination. Fragment values win.
- **Certificates**:
  - Keystores and truststores in PEM, DER, PKCS#12 or JKS format.
  - Subject, issuer, serial number, SHA-256 fingerprint and validity are read from PEM and DER.
  - Warnings for certificates that expire soon (default: 30 days).
- **Find API** (`GET /api/v1/destination/find/{name}`, OData `FindDestination`):
  - Same response shape as SAP BTP.
  - Auth tokens for BasicAuthentication, OAuth2 client credentials and password grant, JWT bearer, and principal propagation. Tokens are cached for `tokenCacheSeconds`.
  - Every lookup is counted and written to the audit log.
- **Secrets**:
  - Covered: passwords, client secrets, token-service passwords, keystore content and passwords.
  - Encrypted at rest (`enc:v1:`, HMAC-SHA256 keystream, encrypt-then-MAC).
  - Write-only: an empty value keeps the stored one. Secrets the authentication type no longer needs are dropped.
- **Connection check**:
  - HTTP probe with a timeout, plus a completeness check of the configuration.
  - Stores ok / warning / failed and a message, shown in the user's language.
- **Import / export** in the SAP BTP JSON format. Exports never contain secrets.
- **Multi-tenancy**:
  - Each tenant has its own data, users and roles.
  - The provider tenant keeps the tenant registry: onboarding with an initial administrator, suspend / activate, offboarding.
  - Plans with quotas: free 10/5/5, standard 250/100/50, enterprise unlimited (destinations / certificates / fragments). Per-tenant limits can override the plan.
- **Security**:
  - Built-in login (JWT): password change, lockout after failed sign-ins.
  - User and role management with the scopes `Read` ⊂ `Lookup` ⊂ `Manage`, plus `Admin`.
  - XSUAA behind the approuter.
- **UI header**:
  - Central search.
  - Notifications: certificates, failed checks, quotas, suspended tenants, changes, locked users, failed sign-ins.
  - Help on the topic of the current page.
  - User menu: profile, settings (theme, density, start page, polling), language en/de, password, sign-out.

## Architecture

```
backend/source/uim/platform/destination/
├── domain/          entities (Destination, Fragment, Certificate, TenantEntry, UserAccount, Role, LogEntry),
│                    value types, enumerations, exceptions + en/de message catalog
├── ports/           driving ports (use cases, services) and driven ports (repositories, gateways: IHttpGateway, ISecretCipher)
├── application/     use cases (destinations, lookup, tenants, housekeeping, IAM), services (TokenBroker,
│                    notifications, search, statistics, demo data), DTOs
├── persistence/     repositories over memory | file | sqlite | mongodb, records, mappers
├── infrastructure/  configuration, security (JWT, XSUAA, HmacSecretCipher, master key), clients (VibeHttpGateway),
│                    i18n, monitoring, workers (housekeeping), container (DI)
└── presentation/    http (REST, auth), odata (V4 engine, $metadata), web (serves frontend/), cli
frontend/            OpenUI5 app (uim.destination): Overview, Destinations, DestinationDetail, Fragments, Certificates, Admin
approuter/           xs-app.json, xs-security.json, package.json
```

See [uml.md](uml.md) for the diagrams and [nafv4.md](nafv4.md) for the NAF v4 description.

## API

The OData V4 service is at `/odata/v4/destination/`.

- **Entity sets**: Destinations, Fragments, Certificates, Tenants, Users, Roles, LogEntries, and the `Statistics` singleton.
- **Actions**: CheckConnection, FindDestination, ExportDestinations, ImportDestinations, RunHousekeeping, UnlockUser, PurgeLogs, SeedDemoData.

REST endpoints under `/api/v1/destination`:

| Method | Path | Scope |
|---|---|---|
| GET/POST/PATCH/PUT/DELETE | `/destinations`, `/fragments`, `/certificates` | Read / Manage |
| POST | `/destinations/{id}/check` | Manage |
| GET | `/certificates/{id}/destinations` | Read |
| GET | `/find/{name}`. Optional query: `serviceInstance`, `fragment`. Optional headers: `X-fragment-name`, `X-user-token`, `X-service-instance` | Lookup |
| GET | `/export` | Lookup |
| POST | `/import` (`{"content": "[…]", "overwrite": false}`) | Manage |
| GET/POST/PATCH/DELETE | `/tenants`, `/users`, `/roles`; GET `/logs` | Admin (tenants: provider tenant only) |
| GET | `/search?q=`, `/notifications`, `/statistics`, `/capabilities`, `/meta` | Read |
| POST | `/demo-data`, `/housekeeping` | Manage |
| POST | `/logs/purge` | Admin |

Authentication endpoints:

- `GET /auth/config`
- `POST /auth/login`
- `GET /auth/me` and `PATCH /auth/me`
- `POST /auth/password`
- `POST /auth/logout`

Health check: `GET /health`.

## Build and run

```bash
cd backend
dub build                       # server; --config=cli for the command line tool
DESTINATION_JWT_SECRET=$(openssl rand -base64 48) DESTINATION_ADMIN_PASSWORD='Admin-Password-1' \
  ./build/uim-destination-platform-service
# UI: http://localhost:8094/app/index.html  (user admin)
dub test                        # unit and flow tests (file, sqlite; MongoDB when DESTINATION_TEST_MONGO_URI is set)
```

Frontend tests (served by the backend):

- `/app/test/unit/unitTests.qunit.html`
- `/app/test/integration/opaTests.qunit.html`. The OPA journey needs open mode and demo content.

## Configuration

Settings are read in this order, each overriding the one before:

1. `backend/config/default.json`
2. `DESTINATION_<KEY>` environment variables
3. `VCAP_SERVICES` (MongoDB binding, user-provided service `destination-config`)

| Key / variable | Default | Meaning |
|---|---|---|
| `port` / `DESTINATION_PORT` | 8094 | Listen port |
| `storage` / `DESTINATION_STORAGE` | file | memory, file, sqlite or mongodb |
| `authMode` / `DESTINATION_AUTH_MODE` | jwt | open, jwt or xsuaa |
| `jwtSecret`, `adminPassword` | — | Built-in login: signing key (≥ 32 characters) and initial admin password |
| `secretKey` / `DESTINATION_SECRET_KEY` | — | Master key of the stored secrets. Set it with several instances or containers. |
| `secretKeyFile` | data/destination.key | Used when `secretKey` is empty. Created with mode 0600 for persistent storage. |
| `allowOutbound` | true | Connection checks and OAuth2 token calls reach the network |
| `connectionTimeoutMs` | 5000 | Timeout of probes and token calls |
| `tokenCacheSeconds` | 300 | Cache of OAuth2 tokens |
| `certificateWarningDays` | 30 | Notification ahead of a certificate's expiry |
| `recheckHours` | 0 | Housekeeping re-checks destinations older than this (0: off) |
| `defaultTenant` | default | Provider tenant (keeps the tenant registry) |
| `defaultLanguage` | en | en or de |

> **The master key must survive.** Without it, the stored destination secrets
> cannot be decrypted. On Cloud Foundry and Kubernetes, put `secretKey` in
> `destination-config` or the `destination-secret`.

## License

Apache 2.0. See the repository root.
