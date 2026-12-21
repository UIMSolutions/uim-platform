# Keystore Service

A keystore service in the style of SAP BTP for the UIM platform. It keeps the
keystores of applications (PKCS#12, JKS, JCEKS and PEM files with client
certificates, trusted certificates, private and secret keys) in one place,
encrypted at rest. Applications look a keystore up by name and get the most
specific one for their subscription, application or account, with the file,
its password and the entries. A Password Storage keeps the secrets that
applications read by alias.

- **Backend**: D, uim-framework 26.12.2 and vibe.d 0.10.7. Hexagonal architecture, REST and OData V4.
- **Frontend**: SAP Fiori 3 / OpenUI5, English and German.
- **Approuter**: SAP BTP / Cloud Foundry (XSUAA), deployed with `mta.yaml`, or Kubernetes (`k8s/`).

## Features

- **Keystores** on three levels: account, application, or subscription of an application.
  - Names are unique per level and owner.
  - The file is checked against its format: JKS and JCEKS magic number and entry count, PKCS#12 structure, PEM blocks.
  - File and password are sealed (`enc:v1:`) and write-only. Rows only show whether a password is set, plus size and SHA-256 fingerprint.
  - The blocks of an uploaded PEM file become its key entries.
  - A disabled keystore is skipped by the lookup and refused for downloads.
- **Key entries**: trusted certificates, own certificates, private keys and secret keys.
  - Certificates are read: subject, issuer, serial number, fingerprint, key algorithm, validity.
  - Private keys show their algorithm (RSA bits, EC curve). Secret keys are 16 to 64 bytes (AES-128 to AES-512) with a rotation date set by hand.
  - Validity states: valid, expiring (within `certificateWarningDays`), expired, not yet valid, unknown.
- **Lookup** (`ResolveKeystore`, `GET /resolve/{name}`): subscription → application → account. Returns the first active keystore of that name with the file, password and entries, plus a resolution trace.
- **Password Storage**: aliases are unique per account and application. A password can link the keystore it opens. Reads are counted and audited.
- **Multi tenancy**: the provider tenant keeps the tenant registry (onboard, suspend, offboard). Each tenant has its own data; the tenant id is the default account. Plan quotas for keystores / entries / passwords: free 10 / 50 / 20, standard 250 / 2,500 / 500, enterprise unlimited.
- **Identity and access**: built-in login (JWT, PBKDF2, lockout), XSUAA or open mode.
  - Scopes: Read ⊂ Lookup ⊂ Manage, plus Admin.
  - Roles: Viewer, Consumer (Keystore Consumer), KeystoreAdministrator, Administrator.
  - Users and roles can be maintained; users can change their own password and profile.
- **UI header**:
  - central search (keystores, entries, passwords; users, roles and tenants for admins)
  - notifications (expired and expiring entries, disabled keystores, quotas, locked users, changes of others)
  - help on the topic of the current page
  - user menu with profile, password change, language (en / de), settings and sign out
- **Audit log**, statistics (28 KPIs), housekeeping worker, demo content.

## Architecture

```
backend/source/uim/platform/keystore/
├── domain/          entities (Keystore, KeyEntry, KeyPassword, TenantEntry, UserAccount, Role, LogEntry),
│                    value types, enumerations, services (resolution, X.509 / keystore file reader),
│                    exceptions + en/de message catalog
├── ports/           driving ports (use cases, services) and driven ports (repositories, ISecretCipher)
├── application/     use cases (keystores, entries, passwords, lookup, tenants, housekeeping, IAM),
│                    services (notifications, search, statistics, capabilities, demo data), DTOs
├── persistence/     repositories over memory | file | sqlite | mongodb, records (kst.* collections), mappers
├── infrastructure/  configuration, security (JWT, XSUAA, HmacSecretCipher, master key), i18n,
│                    monitoring, workers (housekeeping), container (DI)
└── presentation/    http (REST, auth, health), odata (V4 engine, $metadata), web (serves frontend/), cli
frontend/            OpenUI5 app (uim.keystore): Overview, Keystores, KeystoreDetail, Entries, Passwords, Admin
approuter/           xs-app.json, xs-security.json, package.json
```

See [uml.md](uml.md) for the diagrams and [nafv4.md](nafv4.md) for the NAF v4 description.

The older single-module implementation (`dub.sdl`, `source/`, `views/`, `Dockerfile` in this folder) is kept for
reference. The platform builds `keystore/backend`; `k8s/` deploys the image of `backend/Dockerfile`.

## API

REST under `/api/v1/keystore`. Every management call goes through the OData engine, so REST, OData and the CLI
validate and authorize alike.

| Call | Scope | Purpose |
|---|---|---|
| `GET/POST /keystores`, `GET/PATCH/DELETE /keystores/{id}` | Read / Manage | Keystores (`$filter`, `$orderby`, `$top`, `$skip`, `$search`) |
| `GET /keystores/{id}/entries`, `/keystores/{id}/passwords` | Read | Children of a keystore |
| `GET/POST /entries`, `/passwords`, … | Read / Manage | Key entries, stored passwords |
| `GET /resolve/{name}?accountId=&applicationId=&subscriptionId=` | Lookup | The lookup: file, password, entries, resolution |
| `GET /keystores/{id}/download` | Lookup | The same for one keystore (JSON) |
| `GET /keystores/{id}/file` | Lookup | The file itself (binary or PEM, `Content-Disposition`) |
| `GET /password/{alias}?accountId=&applicationId=` | Lookup | A stored password by alias (application first, then account) |
| `GET /passwords/{id}/value` | Lookup | A stored password by id |
| `GET /notifications`, `/search?q=`, `/statistics`, `/capabilities`, `/meta` | Read | Header and key figures |
| `GET/POST /tenants`, `/users`, `/roles`, `GET /logs` | Admin | Administration |
| `POST /housekeeping`, `/demo-data`, `/logs/purge` | Manage / Admin | Operations |

OData V4 under `/odata/v4/keystore`:

- Sets: `Keystores`, `KeyEntries`, `Passwords`, `Tenants`, `Users`, `Roles`, `LogEntries`, `Statistics`.
- Actions: `ResolveKeystore`, `DownloadKeystore`, `ReadPassword`, `RevealPassword`, `RunHousekeeping`, `UnlockUser`, `PurgeLogs`, `SeedDemoData`.

Authentication: `/auth/config`, `/auth/login`, `/auth/me`, `/auth/password`, `/auth/logout`.

## Build and run

```bash
cd backend
dub build                       # server; --config=cli for the command line tool
KEYSTORE_JWT_SECRET=$(openssl rand -base64 48) KEYSTORE_ADMIN_PASSWORD='Admin-Password-1' \
  ./build/uim-keystore-platform-service
# UI: http://localhost:8115/app/index.html  (user admin)
dub test                        # unit and flow tests (file, sqlite; MongoDB when KEYSTORE_TEST_MONGO_URI is set)
```

The CLI works on the same storage as the server:

```bash
./build/uim-keystore-cli seed
./build/uim-keystore-cli upload client.p12 --application=web-shop --password=changeit
./build/uim-keystore-cli resolve client.p12 --application=web-shop --subscription=acme-retail
./build/uim-keystore-cli download erp-truststore --file=erp.jks
./build/uim-keystore-cli password smtp-relay --application=web-shop
./build/uim-keystore-cli entries --validity=expiring
```

Frontend tests (served by the backend):

- `/app/test/unit/unitTests.qunit.html`
- `/app/test/integration/opaTests.qunit.html`. The OPA journey needs open mode and demo content.

## Configuration

Settings are read in this order, each overriding the one before:

1. `backend/config/default.json`
2. `KEYSTORE_<KEY>` environment variables
3. `VCAP_SERVICES` (MongoDB binding, user-provided service `keystore-config`)

| Key / variable | Default | Meaning |
|---|---|---|
| `port` / `KEYSTORE_PORT` | 8115 | Listen port |
| `storage` / `KEYSTORE_STORAGE` | file | memory, file, sqlite or mongodb |
| `authMode` / `KEYSTORE_AUTH_MODE` | jwt | open, jwt or xsuaa |
| `jwtSecret`, `adminPassword` | — | Built-in login: signing key (≥ 32 characters) and initial admin password |
| `secretKey` / `KEYSTORE_SECRET_KEY` | — | Master key of the stored files and passwords. Set it when running several instances or containers. |
| `secretKeyFile` | data/keystore.key | Used when `secretKey` is empty. Created with mode 0600 for persistent storage. |
| `certificateWarningDays` | 30 | Entries count as expiring this many days ahead |
| `maxRequestBytes` | 2097152 | Request body limit (keystore files up to 512 KB, sent as base64) |
| `housekeepingIntervalSeconds` | 300 | Worker interval (0: on demand only) |
| `defaultTenant` | default | Provider tenant (keeps the tenant registry) |
| `defaultLanguage` | en | en or de |

> **The master key must survive.** Without it, the stored keystore files and
> passwords cannot be decrypted. On Cloud Foundry, put `secretKey` in the
> user-provided service `keystore-config`; on Kubernetes, in `keystore-secret`
> (copy `k8s/secret.example.yaml`). The container images keep the key file in
> the `/data` volume.

## Containers and Kubernetes

```bash
docker build -f backend/Dockerfile -t uim-platform/keystore .      # or: podman build -f backend/Containerfile …
docker run -p 8115:8115 -e KEYSTORE_JWT_SECRET=… -e KEYSTORE_ADMIN_PASSWORD=… -v keystore-data:/data uim-platform/keystore
cp k8s/secret.example.yaml k8s/secret.yaml   # fill in; git-ignored
kubectl apply -f k8s/configmap.yaml -f k8s/secret.yaml -f k8s/deployment.yaml -f k8s/service.yaml
```

## License

Apache 2.0. See the repository root.
