# NAF v4 Architecture Description — Destination Service

> NATO Architecture Framework v4 (NAF v4) description of the UIM Platform
> Destination Service. It covers outbound connectivity configuration, the find
> API with merged fragments and auth tokens, certificate management, connection
> checks and multi-tenancy.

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
Destination
├── C1.1  Destination Management
│   ├── C1.1.1  Maintenance of subaccount and service instance destinations (HTTP, RFC, MAIL, LDAP, TCP)
│   ├── C1.1.2  Proxy (Internet, OnPremise, PrivateLink) and 11 authentication types
│   ├── C1.1.3  Additional properties, activation / deactivation
│   └── C1.1.4  Import / export in the SAP BTP format
├── C1.2  Destination Fragments
│   └── C1.2.1  Reusable overrides merged at lookup time (fragment wins)
├── C1.3  Find API (Destination Lookup)
│   ├── C1.3.1  Resolution by name; the service instance destination wins
│   ├── C1.3.2  Merged configuration with decrypted secrets
│   ├── C1.3.3  Auth tokens (Basic, OAuth2 client credentials / password, JWT bearer, principal propagation)
│   └── C1.3.4  Certificates of the destination
├── C1.4  Certificate Management
│   ├── C1.4.1  Keystores and truststores (PEM, DER, PKCS#12, JKS)
│   └── C1.4.2  Validity tracking and expiry notifications
├── C1.5  Connection Check
│   └── C1.5.1  Reachability and completeness, with a stored result
├── C1.6  Multi-Tenancy
│   ├── C1.6.1  Tenant isolation of every resource
│   └── C1.6.2  Tenant registry: onboarding, plans and quotas, suspension
└── C1.7  Cross-Cutting
    ├── C1.7.1  Identity and access: login, password change, users, roles, scopes, lockout
    ├── C1.7.2  Notifications, central search, help, en/de user interface
    └── C1.7.3  Audit log, statistics, housekeeping, health
```

### C2 – Enterprise Vision

| Aspect | Description |
|---|---|
| **Mission** | Provide outbound connectivity management modelled on the SAP BTP Destination service. |
| **Vision** | Applications never hold remote URLs or credentials. They ask for a destination by name and get the configuration, tokens and certificates at runtime. |
| **Scope** | Destinations, fragments, certificates, the find API, connection checks, import / export, tenants and access management. |
| **Stakeholders** | Application developers (consumers), integration architects and destination administrators (maintainers), platform operators (tenants), security officers (audit). |

---

## 3. Service View (NSV)

### NSOV-1 – Service Taxonomy

| Service | Interface | Consumers |
|---|---|---|
| Find API | REST `GET /api/v1/destination/find/{name}`, OData `FindDestination` | Applications (scope Lookup) |
| Configuration | OData V4 `/odata/v4/destination/` and REST `/api/v1/destination/*` | Fiori UI, CLI, automation (scope Manage) |
| Administration | Users, Roles, Tenants, LogEntries | Administrators (scope Admin) |
| Authentication | `/auth/config, login, me, password, logout` | Fiori UI, scripts |
| Health | `/health` | Platform (probes) |

### NSOV-2 – Service Definitions

| Service ID | Name | Path | Methods | Scope |
|---|---|---|---|---|
| SVC-DEST | Destinations | `/api/v1/destination/destinations`, OData `Destinations` | GET, POST, PATCH, PUT, DELETE | Read / Manage |
| SVC-CHECK | Connection check | `/destinations/{id}/check`, OData `CheckConnection` | POST | Manage |
| SVC-FRAG | Fragments | `/fragments`, OData `Fragments` | GET, POST, PATCH, PUT, DELETE | Read / Manage |
| SVC-CERT | Certificates | `/certificates`, OData `Certificates` | GET, POST, PATCH, PUT, DELETE | Read / Manage |
| SVC-FIND | Find API | `/find/{name}`, OData `FindDestination` | GET / POST | Lookup |
| SVC-XCHG | Import / export | `/import`, `/export`, OData `ImportDestinations`, `ExportDestinations` | POST / GET | Manage / Lookup |
| SVC-TEN | Tenants | `/tenants`, OData `Tenants` | GET, POST, PATCH, DELETE | Admin in the provider tenant |
| SVC-IAM | Users, roles | `/users`, `/roles`, OData `UnlockUser` | GET, POST, PATCH, DELETE | Admin |
| SVC-OPS | Notifications, search, statistics, housekeeping, audit log | `/notifications`, `/search`, `/statistics`, `/housekeeping`, `/logs` | GET / POST | Read / Manage / Admin |

---

## 4. Operational View (NOV)

### NOV-2 – Operational Node Connectivity

```
┌──────────────┐  find API (Lookup)    ┌────────────────────────────┐  probes, OAuth2 token calls  ┌──────────────────┐
│ Applications │ ────────────────────> │                            │ ───────────────────────────> │ Remote systems,  │
└──────────────┘                       │  Destination Service :8094 │                              │ token services   │
┌──────────────┐  Fiori UI / OData    │  (backend, D / vibe.d)     │                              └──────────────────┘
│ Maintainers  │ ──> Approuter ──────> │                            │ ──> MongoDB / SQLite / file
└──────────────┘     (XSUAA)           └────────────────────────────┘
```

### NOV-4 – Roles

| Role (built-in / XSUAA role template) | Scopes |
|---|---|
| Viewer | Read |
| Consumer | Read, Lookup |
| DestinationAdministrator | Read, Lookup, Manage |
| Administrator | Read, Lookup, Manage, Admin |

---

## 5. Logical View (NLV)

| Entity | Key relationships |
|---|---|
| `Destination` | Belongs to a tenant. Optional service instance. References 0..n `Fragment` and 0..1 keystore / truststore `Certificate`. |
| `Fragment` | Belongs to a tenant. Referenced by destinations. May reference certificates. |
| `Certificate` | Keystore or truststore. Its kind is immutable. It cannot be deleted while in use. |
| `TenantEntry` | In the provider tenant. Plan, status and limits of a tenant. |
| `UserAccount`, `Role` | Per tenant. Roles bundle the scopes. |
| `LogEntry` | Audit trail per tenant: security, administration, configuration, operation, system. |
| `LookupResult` (DTO) | owner, destinationConfiguration, authTokens, certificates |

---

## 6. Physical View (NPV)

```
SAP BTP Cloud Foundry (mta.yaml)               Kubernetes (k8s/)
├── destination-srv (binary buildpack)         ├── ConfigMap destination-config (storage mongodb, auth jwt)
├── destination-approuter (resources/ = UI)    ├── Secret destination-secret (JWT, admin, SECRET_KEY, Mongo URI)
├── xsuaa (xs-security.json)                   ├── Deployment uim-destination :8094 (read-only root fs)
├── destination-mongodb (existing service)     └── Service :8094
└── destination-config (user-provided: secretKey …)
Docker: backend/Dockerfile, volume /data (sqlite, master key file)
```

---

## 7. Information View (NIV)

| Information | Protection |
|---|---|
| Secrets of destinations and fragments (passwords, client secrets, token-service passwords), keystore content and passwords | Sealed at rest (`enc:v1:`, HMAC-SHA256 keystream, encrypt-then-MAC). Write-only in the API and UI. Decrypted only for the find API (scope Lookup). |
| Master key | Config `secretKey`, otherwise the key file (mode 0600), otherwise random per process (memory storage only) |
| User passwords | PBKDF2 hashes. Lockout after failed sign-ins. |
| Tokens | JWT (HS256) of the built-in login, or XSUAA. OAuth2 tokens of remote systems are cached in memory only. |
| Audit | Every change, lookup, check, sign-in and administration action is logged per tenant. Retention: `logRetentionDays`. |

---

## 8. Architecture Decisions

| ID | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture (domain, ports, application, persistence, infrastructure, presentation) | Business rules independent of vibe.d, storage and UI |
| AD-2 | SAP BTP formats for the find API and import / export | Existing applications and tooling work unchanged |
| AD-3 | Secrets sealed with a service master key | Data stores and backups never hold plain credentials |
| AD-4 | Outbound calls behind `IHttpGateway` (`allowOutbound`) | Testable token broker and checks; can be switched off in restricted networks |
| AD-5 | Fragments merged at lookup time; the fragment wins | Same semantics as SAP BTP; one change updates many destinations |
| AD-6 | Tenant registry in the provider tenant with plan quotas | Multi-tenancy without a second service |
| AD-7 | OData V4 for the Fiori UI, REST for applications | Fiori controls bind directly; simple calls for consumers |
| AD-8 | Port 8094 | UIM platform port allocation |
