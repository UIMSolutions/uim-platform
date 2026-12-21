# NAF v4 Architecture Description — Keystore Service

> NATO Architecture Framework v4 (NAF v4) description of the UIM Platform
> Keystore Service. It covers keystore storage on the account, application and
> subscription level, key entries with validity monitoring, the lookup by name,
> the Password Storage and multi-tenancy.

---

## 1. NAF v4 Grid Mapping

| NAF View | Viewpoint | Section |
|---|---|---|
| **NCV**: Capability View | C1 Capability Taxonomy, C2 Enterprise Vision | §2 |
| **NSV**: Service View | NSOV-1 Service Taxonomy, NSOV-2 Service Definitions | §3 |
| **NOV**: Operational View | NOV-2 Operational Node Connectivity, NOV-4 Roles | §4 |
| **NLV**: Logical View | NLV-1 Logical Data Model | §5 |
| **NPV**: Physical View | NPV-1 Physical Deployment | §6 |
| **NIV**: Information View | NIV-1 Information Structure, security of the information | §7 |
| Architecture decisions | | §8 |

---

## 2. Capability View (NCV)

### C1 – Capability Taxonomy

```
Keystore
├── C1.1  Keystore Management
│   ├── C1.1.1  Upload of PKCS#12, JKS, JCEKS and PEM files (format check, size limit 512 KB)
│   ├── C1.1.2  Levels: account, application, subscription; unique names per level and owner
│   ├── C1.1.3  Keystore password, enable / disable, cascade delete of entries
│   └── C1.1.4  Download of the file
├── C1.2  Key Entries
│   ├── C1.2.1  Trusted certificates, certificates, private keys, secret keys
│   ├── C1.2.2  X.509 details (subject, issuer, serial, fingerprint, key algorithm, validity)
│   └── C1.2.3  Validity monitoring and expiry notifications; PEM blocks imported on upload
├── C1.3  Lookup
│   ├── C1.3.1  Resolution by name: subscription → application → account, disabled ones skipped
│   └── C1.3.2  File, password and entries opened, plus the resolution trace
├── C1.4  Password Storage
│   └── C1.4.1  Secrets by alias per account and application; counted and audited reads
├── C1.5  Multi-Tenancy
│   ├── C1.5.1  Tenant isolation of every resource; the tenant is the default account
│   └── C1.5.2  Tenant registry: onboarding, plans and quotas, suspension, offboarding
└── C1.6  Cross-Cutting
    ├── C1.6.1  Identity and access: login, password change, users, roles, scopes, lockout
    ├── C1.6.2  Notifications, central search, help, en/de user interface, settings
    └── C1.6.3  Audit log, statistics, housekeeping, health
```

### C2 – Enterprise Vision

| Aspect | Description |
|---|---|
| **Mission** | Provide key and certificate storage for applications, modelled on the SAP BTP Keystore service. |
| **Vision** | Applications never ship keystores or their passwords. They ask for a keystore by name and get the right one for their subscription, application or account at runtime. |
| **Scope** | Keystores, key entries, stored passwords, the lookup, tenants and access management. |
| **Stakeholders** | Application developers (consumers), security administrators (maintainers), platform operators (tenants), security officers (audit). |

---

## 3. Service View (NSV)

### NSOV-1 – Service Taxonomy

| Service | Interface | Consumers |
|---|---|---|
| Lookup | REST `GET /api/v1/keystore/resolve/{name}`, `/keystores/{id}/file`, `/password/{alias}`; OData `ResolveKeystore`, `DownloadKeystore`, `ReadPassword` | Applications (scope Lookup) |
| Maintenance | OData V4 `/odata/v4/keystore/` and REST `/api/v1/keystore/*` | Fiori UI, CLI, automation (scope Manage) |
| Administration | Users, Roles, Tenants, LogEntries | Administrators (scope Admin) |
| Authentication | `/auth/config, login, me, password, logout` | Fiori UI, scripts |
| Health | `/health` | Platform (probes) |

### NSOV-2 – Service Definitions

| Service ID | Name | Path | Methods | Scope |
|---|---|---|---|---|
| SVC-KS | Keystores | `/api/v1/keystore/keystores`, OData `Keystores` | GET, POST, PATCH, PUT, DELETE | Read / Manage |
| SVC-ENT | Key entries | `/entries`, `/keystores/{id}/entries`, OData `KeyEntries` | GET, POST, PATCH, PUT, DELETE | Read / Manage |
| SVC-PWD | Password Storage | `/passwords`, OData `Passwords` | GET, POST, PATCH, PUT, DELETE | Read / Manage |
| SVC-RES | Lookup | `/resolve/{name}`, OData `ResolveKeystore` | GET / POST | Lookup |
| SVC-DL | Download | `/keystores/{id}/download`, `/keystores/{id}/file`, OData `DownloadKeystore` | GET / POST | Lookup |
| SVC-READ | Read password | `/password/{alias}`, `/passwords/{id}/value`, OData `ReadPassword`, `RevealPassword` | GET / POST | Lookup |
| SVC-TEN | Tenants | `/tenants`, OData `Tenants` | GET, POST, PATCH, DELETE | Admin in the provider tenant |
| SVC-IAM | Users, roles | `/users`, `/roles`, OData `UnlockUser` | GET, POST, PATCH, DELETE | Admin |
| SVC-OPS | Notifications, search, statistics, housekeeping, audit log | `/notifications`, `/search`, `/statistics`, `/housekeeping`, `/logs` | GET / POST | Read / Manage / Admin |

---

## 4. Operational View (NOV)

### NOV-2 – Operational Node Connectivity

```
┌──────────────┐  lookup, download,      ┌────────────────────────────┐
│ Applications │  passwords (Lookup)     │                            │
│              │ ──────────────────────> │  Keystore Service :8115    │
└──────────────┘                         │  (backend, D / vibe.d)     │
┌──────────────┐  Fiori UI / OData       │                            │ ──> MongoDB / SQLite / file
│ Maintainers  │ ──> Approuter ────────> │                            │     (files and secrets sealed)
└──────────────┘     (XSUAA)             └────────────────────────────┘
```

The service makes no outbound calls.

### NOV-4 – Roles

| Role (built-in / XSUAA role template) | Scopes |
|---|---|
| Viewer | Read |
| Consumer (Keystore Consumer) | Read, Lookup |
| KeystoreAdministrator | Read, Lookup, Manage |
| Administrator | Read, Lookup, Manage, Admin |

---

## 5. Logical View (NLV)

| Entity | Key relationships |
|---|---|
| `Keystore` | Belongs to a tenant. Level account / application / subscription with owner `account[/application[/subscription]]`. Has 0..n `KeyEntry`. Sealed file and password. |
| `KeyEntry` | Belongs to exactly one keystore (immutable). Alias unique per keystore. Sealed content. |
| `KeyPassword` | Per tenant. Alias unique per account and application. Optional reference to the keystore it opens (unlinked when the keystore is deleted). Sealed value. |
| `TenantEntry` | In the provider tenant. Plan, status and limits of a tenant. |
| `UserAccount`, `Role` | Per tenant. Roles bundle the scopes. |
| `LogEntry` | Audit trail per tenant: security, administration, configuration, operation, system. |
| `LookupResult` (DTO) | keystore, owner, file, password, entries, resolution steps |

---

## 6. Physical View (NPV)

```
SAP BTP Cloud Foundry (mta.yaml)              Kubernetes (k8s/)
├── keystore-srv (binary buildpack, :8115)    ├── ConfigMap keystore-config (storage mongodb, auth jwt)
├── keystore-approuter (resources/ = UI)      ├── Secret keystore-secret (JWT, admin, SECRET_KEY, Mongo URI)
├── keystore-xsuaa (xs-security.json)         ├── Deployment keystore :8115 (non-root, read-only root fs)
├── keystore-mongodb (existing service)       └── Service keystore :8115
└── keystore-config (user-provided: secretKey …)
Docker / Podman: backend/Dockerfile, backend/Containerfile, volume /data (sqlite, master key file)
```

---

## 7. Information View (NIV)

| Information | Protection |
|---|---|
| Keystore files and passwords, entry contents, stored password values | Sealed at rest (`enc:v1:`, HMAC-SHA256 keystream, encrypt-then-MAC). Write-only in the API and UI. Opened only for the lookup, download and password reads (scope Lookup). |
| Master key | Config `secretKey`, otherwise the key file (mode 0600), otherwise random per process (memory storage only) |
| User passwords | PBKDF2 hashes. Lockout after failed sign-ins. |
| Tokens | JWT (HS256) of the built-in login, or XSUAA |
| Audit | Every change, lookup (also failed ones), download, password read, sign-in and administration action is logged per tenant. Retention: `logRetentionDays`. |

---

## 8. Architecture Decisions

| ID | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture (domain, ports, application, persistence, infrastructure, presentation) | Business rules independent of vibe.d, storage and UI |
| AD-2 | SAP lookup order subscription → application → account | Subscribers can override what an application ships; the account gives defaults |
| AD-3 | Files and secrets sealed with a service master key | Data stores and backups never hold plain keys or passwords |
| AD-4 | Files checked on upload (magic numbers, PKCS#12 structure, PEM blocks), not opened | No keystore passwords needed for maintenance; corrupt files are refused early |
| AD-5 | Key entries maintained next to the file; PEM blocks imported automatically | Validity monitoring without opening binary keystores |
| AD-6 | Tenant registry in the provider tenant with plan quotas; tenant = default account | Multi-tenancy without a second service |
| AD-7 | OData V4 for the Fiori UI, REST for applications | Fiori controls bind directly; simple calls (and raw file downloads) for consumers |
| AD-8 | Port 8115 | UIM platform port allocation |
