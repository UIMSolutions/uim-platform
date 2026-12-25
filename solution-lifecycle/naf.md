# NAF v4 Architecture Description — Solution Lifecycle Service

| | |
|---|---|
| Architecture | UIM Solution Lifecycle Service 3.0 |
| Scope | MTA archives, solutions, operations, subscriptions, identity and access, multi tenancy |
| Status | implemented (backend, Fiori UI, approuter, MTA); the deployer behind the gateway is simulated |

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
Solution Lifecycle
├── C1.1 Archive Management
│   ├── register MTA archives, check the deployment descriptor
│   └── protection of archives in use
├── C1.2 Solution Management
│   ├── deploy, update, undeploy with extension descriptor
│   ├── module states and URLs
│   └── detection of available updates
├── C1.3 Operations
│   ├── progress, log, abort
│   └── housekeeping of ended operations (retention)
├── C1.4 Provisioning across Tenants
│   ├── provided solutions
│   └── subscribe, unsubscribe
├── C1.5 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes (Read, Deploy, Manage, Admin), profile, password change
│   └── audit log
├── C1.6 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (solutions, subscriptions, users)
├── C1.7 File Storage
│   ├── archive files, descriptors, documents per tenant
│   └── checksum check against the archive
└── C1.8 User Assistance
    ├── central search, notifications, key figures, help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: every tenant sees which solutions run in which version, can change them traceably and share them with other tenants.
- **Principles**: the domain is free of frameworks; REST, OData and CLI share one model and the same use cases; messages are localized; tenants are isolated; every change is audited.
- **Limits**: the bundled deployer is simulated. Files are stored on a file system, not in the database.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Archives | OData `MtaArchives`; REST `/mta-archives` | Fiori UI, build pipelines, CLI |
| S2 Solutions | OData `Mtas`, `DeployMta`, `UpdateMta`, `UndeployMta`; REST `/mtas` | Fiori UI, pipelines, CLI |
| S3 Operations | OData `MtaOperations`, `PollOperation`, `AbortOperation`; REST `/operations` | Fiori UI, pipelines |
| S4 Subscriptions | OData `MtaSubscriptions`, `ProvidedSolutions`, `SubscribeMta`, `UnsubscribeMta`; REST `/subscriptions`, `/provided-solutions` | consumer tenants |
| S5 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S6 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S7 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | shell header, dashboards |
| S9 Files | REST `/files`; console `/ui/files` | pipelines, console |
| S10 Web console | `/ui` (HTML, htmx) | browsers |
| S8 Platform operations | `/health`, `RunHousekeeping`, `PurgeLogs`, workers | platform, operators |

### Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Register archive | descriptor or id and version, file facts | archive | Deploy; descriptor consistent; one per id, namespace and version |
| Deploy | archive, type, space, extension descriptor | operation `queued` | Deploy; quota; not deployed in the space yet |
| Update | solution, archive | operation | Deploy; same MTA id and namespace; no active operation |
| Undeploy | solution | operation | Manage; no subscribers |
| Subscribe | provider tenant, MTA id | operation | Deploy; provided and running; quota; not the own tenant |
| Abort | operation | operation `aborted` | Deploy; still active |
| Login | user, password, tenant | token with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, Admin |

## 4. Operational View

```
[Browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [Solution Lifecycle service] --> [MongoDB | SQLite | JSON file]
[Pipeline / CLI] --archives, deployments--------> [Solution Lifecycle service] --> [IDeploymentGateway: simulated]
```

Without the approuter the service serves the Fiori app under `/app` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse archives, solutions, operations, subscriptions and key figures |
| Deployer | Read, Deploy | register archives, deploy, update, subscribe, abort |
| SolutionManager | Read, Deploy, Manage | undeploy, unsubscribe, delete archives, demo content, housekeeping |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

Scenario: a developer registers version 1.2.0 of `com.example.shop`. The deployers are notified that the solution in `prod` (1.1.0) can be updated. One of them starts the update and follows its progress; the solution shows 1.2.0 when the operation has finished. The provider tenant deploys `com.example.invoicing` as *provided*; tenant `acme` subscribes to it, and from then on it cannot be undeployed.

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | MtaArchive, Mta, MtaOperation, MtaSubscription, TenantEntry, UserAccount, Role, LogEntry; versions, modules; descriptor check, upgrades, quotas, roles; message catalog (en/de) |
| Ports | driving: archives, IManageSolutions, IFollowOperations, tenants, users, roles, access, housekeeping, notifications, search, statistics; driven: repositories, unit of work, IDeploymentGateway, password hasher, token issuer, IAuditTrail, IClock |
| Application | ManageArchivesUseCase, SolutionLifecycleUseCase, tenants, users, roles, access, housekeeping; notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB; file storage in memory or on disk |
| Infrastructure | configuration, security, tenant guard, language, logging, metrics, simulated deployment gateway, operations and housekeeping workers, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, web console (Diet, tabler.io, htmx), Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | solution-lifecycle-srv, solution-lifecycle-approuter, XSUAA, user-provided config | MongoDB service |
| Container (`Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret | SQLite volume or MongoDB |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | plan, status, limits (solutions, subscriptions, users) | owns all other entities (tenantId) |
| MtaArchive | mtaId, mtaVersion, namespace, fileName, size, checksum, targetPlatforms, descriptor, modules, dependencies | 1 : n Mta, MtaOperation |
| Mta | mtaId, mtaVersion, solutionType, spaceId, status, modules, deployedAt | n : 1 MtaArchive; 1 : n MtaOperation, MtaSubscription |
| MtaOperation | operationType, status, progressPercent, log, errorMessage, previousVersion | n : 1 Mta or MtaSubscription |
| MtaSubscription | mtaId, mtaVersion, providerTenantId, status | n : 1 Mta (of the provider) |
| StoredFile | name, folder, mimeType, sizeBytes, sha256, uploadedBy | n : 0..1 MtaArchive |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |

Operation states: `queued` → `running` → `finished` | `failed` | `aborted`. The states of solutions and subscriptions are in [uml.md](uml.md).

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | the same validation and authorization in every channel |
| AD-2 | Changes run as asynchronous operations (202) | deployments take minutes; callers follow or poll them |
| AD-3 | The effect is applied only when the operation ends | a failed or aborted update never shows a version that does not run |
| AD-4 | The deployer is a port, `IDeploymentGateway`; the bundled one is simulated | the lifecycle is complete and testable without a platform account |
| AD-5 | Archives keep facts and descriptor; the file is optional and lives behind its own port, `IFileStorage` | the lifecycle does not depend on large files; the adapter can be replaced by an object store |
| AD-6 | One active operation per target | no overlapping changes |
| AD-7 | Subscribers protect a provided solution from undeployment and its tenant from offboarding | consumers do not lose a solution silently |
| AD-8 | Tenants from the token and a tenant registry; XSUAA in `dedicated` mode | the same model as the other services of the platform; tenants never come from headers or parameters |
| AD-9 | Messages are stored as keys with arguments | notifications and errors read in English and German |
| AD-10 | The web console is rendered on the server and calls the driving ports | no Node build; the same use cases and rights as the APIs |
| AD-11 | The console reads the rights from the roles on every request | revoked roles and locked users take effect at once |
