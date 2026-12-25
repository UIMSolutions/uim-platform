# NAF v4 Architecture Description — PostgreSQL Hyperscaler Option Service

| | |
|---|---|
| Architecture | UIM PostgreSQL Hyperscaler Option Service 2.0 |
| Scope | PostgreSQL instances and what belongs to them, service plans, identity and access, multi tenancy |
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
PostgreSQL Hyperscaler Option
├── C1.1 Instance Lifecycle
│   ├── service plans: size limits, connections, several zones
│   └── instances on AWS, Azure, Google Cloud, Alibaba Cloud: activate, start, stop
├── C1.2 Application Access
│   └── bindings: generated user, SSL mode, expiry, revoke
├── C1.3 Protection
│   ├── backup policies: window, retention, result, overdue detection
│   └── maintenance windows: begin, complete, next date
├── C1.4 Database Administration
│   ├── database users and roles: lock, unlock
│   ├── extensions: enable, disable
│   └── engine settings within the plan
├── C1.5 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes (Read, Operate, Manage, Admin), profile, password change
│   └── audit log
├── C1.6 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── tenant plans and quotas (instances, bindings, users)
└── C1.7 User Assistance
    ├── central search, notifications, key figures
    ├── help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: every PostgreSQL instance has a known state, known users and a backup, and nobody finds out about a failed backup or an expired access by accident.
- **Principles**: the domain is free of frameworks; REST, OData and CLI share one model and the same use cases; every message is localized; tenants are isolated; every change is audited.
- **Limits**: the service records states and does not call the hyperscaler or the databases. An integration that carries the changes out would implement a gateway port and use the audit log or REST.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Plans and instances | OData `Plans`, `Instances`, `ActivateInstance`, `StartInstance`, `StopInstance`; REST `/plans`, `/instances` … | Fiori UI, managers, CLI |
| S2 Bindings | OData `Bindings`, `RevokeBinding`; REST `/bindings` | managers, applications' operators |
| S3 Protection | OData `BackupPolicies`, `MaintenanceWindows`, `RunBackup`, `StartMaintenance`, `CompleteMaintenance` | operators, backup jobs |
| S4 Database administration | OData `DatabaseUsers`, `Extensions`, `Configurations`, `LockDatabaseUser`, `UnlockDatabaseUser`, `EnableExtension`, `DisableExtension` | operators, managers |
| S5 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S6 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S7 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | shell header, dashboards |
| S8 Operations | `/health`, `RunHousekeeping`, `PurgeLogs`, housekeeping worker | platform, operators |

### Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Create instance | name, plan, region, size | instance `provisioning` | Manage; within the plan and the tenant's quota |
| Activate instance | instance, host | instance `active` | Manage; host required |
| Start / stop instance | instance | instance `active` / `stopped` | Operate |
| Bind application | instance, application, name | binding `active`, database user | Manage; instance active, quota, SSL |
| Record backup | policy, optional reason | policy `succeeded` / `failed`, next backup | Operate; instance active |
| Complete maintenance | window | window `completed`, next date | Operate |
| Delete instance | instance | | Manage; no active binding |
| Login | user, password, tenant | token with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, Admin |

## 4. Operational View

```
[Browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [PostgreSQL service] --> [MongoDB | SQLite | JSON file]
[CLI / integration] ----------REST----------------> [PostgreSQL service]
```

Without the approuter the service serves the Fiori app under `/app` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse plans, instances and key figures |
| DatabaseOperator | Read, Operate | start and stop instances, record backups and maintenance, switch extensions, lock database users |
| InstanceManager | Read, Operate, Manage | maintain plans, instances and what belongs to them |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

Scenario: a manager creates the instance "Orders" with the premium plan and activates it with its host name. The manager binds the application `shop-backend`, adds a backup policy and a maintenance window. The operator records the nightly backups; when one fails, everybody sees it in the notifications. The binding of an auditor expires after five days and housekeeping ends it.

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | ServicePlan, ServiceInstance, ServiceBinding, Configuration, BackupPolicy, DatabaseUser, DatabaseExtension, MaintenanceWindow, TenantEntry, UserAccount, Role, LogEntry; state machines (nextStates, canTransition), schedules, quotas, roles; message catalog (en/de) |
| Ports | driving: IManagePlans, IManageInstances, IManageBindings, IManageConfigurations, IManageBackupPolicies, IManageDatabaseUsers, IManageExtensions, IManageMaintenanceWindows, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IHousekeeping, IAuditLog, INotifications, ISearch, statistics; driven: repositories, unit of work, IPasswordHasher, ITokenIssuer, IAuditTrail, IClock |
| Application | ResourceInteractor (generic create, change, delete), MaintainedInteractor and LifecycleInteractor (states) and the use cases on top; notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB |
| Infrastructure | configuration, security, tenant guard, language, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | postgres-srv, postgres-approuter, XSUAA, user-provided config | MongoDB service |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret, PersistentVolumeClaim | SQLite volume or MongoDB |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | plan, status, limits (instances, bindings, users) | owns all other entities (tenantId) |
| ServicePlan | tier, memory, storage, connections, several zones, available | 1 : n instances |
| ServiceInstance | hyperscaler, region, engine version, size, endpoint, status | n : 1 plan; 1 : n or 1 : 0..1 of the six below |
| ServiceBinding | appId, username, sslMode, expiresAt, status | n : 1 instance |
| DatabaseUser | username, roles, status | n : 1 instance |
| DatabaseExtension | name, version, schema, status | n : 1 instance |
| BackupPolicy | window, retention, location, status, last and next backup, last error | 0..1 : 1 instance |
| MaintenanceWindow | weekday, hour, duration, status, last and next maintenance | 0..1 : 1 instance |
| Configuration | connections, work memory, shared buffers, locale, audit log | 0..1 : 1 instance |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |

The state machines are in [backend/docs/postgres.md](backend/docs/postgres.md) and [uml.md](uml.md).

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | the same validation and authorization in every channel |
| AD-2 | The service records states and does not call the hyperscaler or the databases | those calls need credentials of the customer; a gateway port can add them without touching the use cases |
| AD-3 | State machines in the domain; a PATCH of `status` follows them, too | no channel can bring a resource into an impossible state |
| AD-4 | One backup policy, maintenance window and set of engine settings per instance | there is one answer to "when is this instance backed up?" |
| AD-5 | No database passwords are stored | the platform hands the credentials to the application |
| AD-6 | Database users and the users of this service are separate entities | rights in a database must not grant rights here |
| AD-7 | Deleting an instance needs its bindings to have ended, then cascades | protects applications without forcing many single deletes |
| AD-8 | Multi tenancy through the tenant registry and the tenant of the token; XSUAA in `dedicated` mode | the same model as the other services of the platform; tenants never come from headers or parameters |
| AD-9 | Messages are stored as keys with arguments | notifications and errors read in English and German |
