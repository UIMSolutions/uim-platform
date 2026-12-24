# NAF v4 Architecture Description — Snowflake Connect Service

| | |
|---|---|
| Architecture | UIM Snowflake Connect Service 3.0 |
| Scope | Snowflake accounts and what lives in them, provisioning requests, identity and access, multi tenancy |
| Status | implemented (backend, Fiori UI, approuter, MTA) |

## 1. NAF v4 Grid Mapping

| NAF v4 viewpoint | Section |
|---|---|
| C1 Capability Taxonomy, C2 Enterprise Vision | 2 |
| S1 Service Taxonomy, S3 Service Interfaces | 3 |
| L2 Logical Scenario, L4 Logical Activities | 4 |
| Lr Lines / logical resources | 5 |
| P2 Resource Structure | 6 |
| L7 Information Model | 7 |
| Ar Architecture Rationale | 8 |

## 2. Capability View

### C1 – Capability Taxonomy

```
Snowflake Connect
├── C1.1 Provisioning
│   ├── requests for accounts: process, complete, reject, cancel
│   └── account lifecycle: activate, suspend
├── C1.2 Data Integration
│   ├── zero-copy connectors to SAP Business Data Cloud: enroll, revoke
│   └── data product shares: synchronize, revoke, out-of-date detection
├── C1.3 Compute and Storage
│   ├── warehouses: size, credits per hour, auto suspend, start, suspend
│   └── databases: retention, drop, restore
├── C1.4 Privileges inside the accounts (Snowflake roles)
├── C1.5 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes (Read, Operate, Manage, Admin), profile, password change
│   └── audit log
├── C1.6 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (accounts, warehouses, users)
└── C1.7 User Assistance
    ├── central search, notifications, key figures
    ├── help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: every Snowflake account that works with SAP Business Data Cloud has an owner, a known state and a visible cost, and nobody needs an administrator to ask for a new one.
- **Principles**: the domain is free of frameworks; REST, OData and CLI share one model and the same use cases; every message is localized; tenants are isolated; every change is audited.
- **Limits**: the service records states and does not call Snowflake or BDC. An integration that carries the changes out would implement a gateway port and use the audit log or REST.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Accounts | OData `Accounts`, `ActivateAccount`, `SuspendAccount`; REST `/accounts` … | Fiori UI, managers, CLI |
| S2 Requests | OData `ProvisioningRequests`, `ProcessRequest`, `CompleteRequest`, `FailRequest`, `CancelRequest`; REST `/requests` … | requesters, managers |
| S3 Data integration | OData `Connectors`, `Shares`, `EnrollConnector`, `RevokeConnector`, `SyncShare`, `RevokeShare` | managers, operators |
| S4 Compute and storage | OData `Warehouses`, `Databases`, `SnowflakeRoles`, `StartWarehouse`, `SuspendWarehouse`, `DropDatabase`, `RestoreDatabase` | operators, managers |
| S5 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S6 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S7 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | shell header, dashboards |
| S8 Operations | `/health`, `RunHousekeeping`, `PurgeLogs`, housekeeping worker | platform, operators |

### Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Request account | account name, region, administrator | request `pending` | Operate |
| Complete request | request, optional account | request `completed`, account | Manage; without an account a pending one is created within the account quota |
| Activate account | account, optional URLs | account `active` | Manage |
| Enroll connector | connector, BDC tenant | connector `active` | Manage; account active |
| Start warehouse | warehouse | warehouse `started` | Operate; account active |
| Synchronize share | share | share `active`, time of synchronization | Operate; account and connector active |
| Restore database | database | database `active` | Manage; within the retention |
| Delete account | account | | Manage; nothing in it runs or is active |
| Login | user, password, tenant | token with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, Admin |

## 4. Operational View

```
[Browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [Snowflake Connect service] --> [MongoDB | SQLite | JSON file]
[CLI / integration] ----------REST----------------> [Snowflake Connect service]
```

Without the approuter the service serves the Fiori app under `/app` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse accounts, requests and key figures |
| DataOperator | Read, Operate | run warehouses, synchronize shares, request accounts |
| AccountManager | Read, Operate, Manage | maintain accounts and what lives in them, process requests |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

Scenario: an operator requests the account "Marketing Insights". A manager processes and completes the request, which creates the pending account, and activates it with the URLs received from Snowflake. The manager adds a connector, enrolls it with the BDC tenant and shares the data product `sap.s4com:SalesOrder:v1`. The operator synchronizes the share and starts a warehouse. A warehouse without auto suspend shows up in the notifications.

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | SnowflakeAccount, ZerocopyConnector, SnowflakeWarehouse, SnowflakeDatabase, DataProductShare, SnowflakeRole, ProvisioningRequest, TenantEntry, UserAccount, Role, LogEntry; state machines (nextStates, canTransition), credits per hour, quotas, roles; message catalog (en/de) |
| Ports | driving: IManageAccounts, IManageConnectors, IManageWarehouses, IManageDatabases, IManageShares, IManageSnowflakeRoles, IManageRequests, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IHousekeeping, IAuditLog, INotifications, ISearch, statistics; driven: repositories, unit of work, IPasswordHasher, ITokenIssuer, IAuditTrail, IClock |
| Application | ResourceInteractor (generic create, change, delete), LifecycleInteractor (states) and the use cases on top; notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB |
| Infrastructure | configuration, security, tenant guard, language, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | snowflake-srv, snowflake-approuter, XSUAA, user-provided config | MongoDB service |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret, PersistentVolumeClaim | SQLite volume or MongoDB |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | plan, status, limits (accounts, warehouses, users) | owns all other entities (tenantId) |
| SnowflakeAccount | name, region, administrator, URLs, status, activatedAt | 1 : n of the five below |
| ZerocopyConnector | name, invitationLink, bdcTenantId, status, enrolledAt | n : 1 account; 1 : n shares |
| SnowflakeWarehouse | name, size, autoSuspend, autoResume, status | n : 1 account |
| SnowflakeDatabase | name, retentionDays, status, droppedAt | n : 1 account |
| DataProductShare | shareName, dataProductId, tableCount, status, lastSyncAt | n : 1 account; n : 0..1 connector |
| SnowflakeRole | name, privileges, active | n : 1 account |
| ProvisioningRequest | accountName, region, administrator, status, requestedBy, errorMessage | 0..1 resulting account |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |

The state machines are in [backend/docs/snowflake.md](backend/docs/snowflake.md) and [uml.md](uml.md).

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | the same validation and authorization in every channel |
| AD-2 | The service records states and does not call Snowflake or BDC | those calls need credentials and contracts of the customer; a gateway port can add them without touching the use cases |
| AD-3 | State machines in the domain; a PATCH of `status` follows them, too | no channel can bring a resource into an impossible state |
| AD-4 | Children are looked up by `accountId`; their account is fixed after the create | what lives in an account does not move in Snowflake either |
| AD-5 | Deleting an account needs everything in it to be idle, then cascades | protects running resources without forcing many single deletes |
| AD-6 | Snowflake roles and the roles of this service are separate entities | privileges in Snowflake must not grant rights here |
| AD-7 | Quotas count accounts and warehouses | they drive the cost |
| AD-8 | Multi tenancy through the tenant registry and the tenant of the token; XSUAA in `dedicated` mode | the same model as the other services of the platform; tenants never come from headers or parameters |
| AD-9 | Messages are stored as keys with arguments | notifications and errors read in English and German |
