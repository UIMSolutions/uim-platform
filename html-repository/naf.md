# NAF v4 Architecture Description — HTML5 Application Repository Service

| Item | Value |
| --- | --- |
| Architecture | UIM HTML5 Application Repository Service 3.0 |
| Scope | app hosts, applications and versions, file and archive upload, deploy / rollback / undeploy, routes and content delivery, identity and access, multi tenancy |
| Status | implemented (backend, Fiori UI, tabler.io web UI, approuter, MTA) |

## 1. NAF v4 Grid Mapping

| NAF v4 viewpoint | Section |
| --- | --- |
| C1 Capability Taxonomy, C2 Enterprise Vision | 2 |
| S1 Service Taxonomy, S3 Service Interfaces | 3 |
| L2 Logical Scenario, L4 Logical Activities | 4 |
| Lr Lines / logical resources | 5 |
| P2 Resource Structure | 6 |
| L7 Information Model | 7 |
| Ar Architecture Rationale | 8 |

## 2. Capability View

### C1 – Capability Taxonomy

```text
HTML5 Application Repository
├── C1.1 Content Management
│   ├── app hosts with size limits (plan app-host / app-runtime); suspend and resume
│   ├── applications (name, title, cloud service, visibility, labels)
│   ├── versions with semantic codes: draft → active → deprecated → archived; copy
│   └── files and ZIP archives into drafts (content type, size, SHA-256)
├── C1.2 Release
│   ├── atomic deploy with blockers (suspended host, empty version, missing entry point, size limit)
│   ├── rollback to a deprecated version, undeploy
│   └── deployment history (also failed attempts) and its housekeeping
├── C1.3 Delivery
│   ├── content by application name or through routes (longest source, priority)
│   ├── private and public content, anonymous routes
│   ├── ETag / 304, Cache-Control, single page application fallback
│   └── LRU content cache per tenant
├── C1.4 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes (Read, Deploy, Manage, Admin), profile, password change
│   └── audit log
├── C1.5 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (app hosts, applications, users)
└── C1.6 User Assistance
    ├── central search, notifications, key figures, route tester
    ├── help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: HTML5 applications are released like software. Every version stays reproducible, a release takes one atomic step, a rollback takes one click, and everyone can see what is live, what failed and why.
- **Principles**: the domain is free of frameworks; REST, OData, the web UI and the CLI share one model and the same use cases; released content is immutable; every message is localized; tenants are isolated; every change is audited.
- **Limits**: the service stores and serves static content. It builds nothing (the CI pipeline uploads the build output) and runs no server-side code of the applications.

## 3. Service View

| Service | Interface | Consumers |
| --- | --- | --- |
| S1 App hosts | OData `AppHosts`, `SuspendHost`, `ResumeHost`; REST `/app-hosts` | content administrators, Fiori UI, CLI |
| S2 Applications and versions | OData `Apps`, `AppVersions`, `CopyVersion`, `ArchiveVersion`; REST `/apps`, `/versions` | developers, CI pipelines |
| S3 Files | OData `AppFiles`; REST `/versions/{id}/files`, `/versions/{id}/archive`, `/files/{id}/content` | CI pipelines, developers |
| S4 Release | OData `DeployApp`, `UndeployApp`, `Deployments`; REST `/apps/{id}/deploy`, `/deployments` | developers, CI/CD |
| S5 Routes | OData `AppRoutes`, `ResolveRoute`; REST `/routes`, `/routes/resolve` | content administrators, approuter operators |
| S6 Content delivery | `GET/HEAD /content/<app>/…`, `/serve/…`, `/tenants/<t>/…` | browsers, approuters, launchpads |
| S7 Identity and access | `/auth/*`, OData `Users`, `Roles`, `UnlockUser` | all users, administrators |
| S8 Tenants | OData `Tenants` (provider tenant) | provider administrators |
| S9 Assistance | `/notifications`, `/search`, `/statistics`, `Statistics` singleton | Fiori UI, web UI |

### Service Definitions

- **S4 Release** guarantees that exactly one version of an application is active, that a deploy either fully succeeds or changes nothing, and that every attempt is recorded.
- **S6 Content delivery** serves only active versions of deployed applications on active hosts; private content needs a token with Read; responses are cacheable and validated by ETag.

## 4. Operational View

### L2 – Logical Scenario: release of an application

1. A content administrator creates an app host (Manage) and a route `/orders` (Manage).
2. A developer (Deploy) creates the application `orders` and the draft version `1.0.0`.
3. The CI pipeline uploads `dist.zip` into the draft; the service extracts it.
4. The developer deploys `1.0.0`: the service checks the blockers and switches the active version.
5. Users open `/orders/` behind the approuter; the content comes from the cache after the first request.
6. Version `1.1.0` (a copy of `1.0.0`, changed) is deployed; `1.0.0` becomes deprecated.
7. A defect is found: the developer deploys `1.0.0` again (rollback); the history shows both steps.

### L4 – Logical Activities

| Activity | Actor | Rule |
| --- | --- | --- |
| Upload | Deploy | drafts only; size limits of file, archive, tenant and host |
| Deploy / rollback | Deploy | draft or deprecated version; entry point present; host active and large enough |
| Undeploy | Deploy | the application is deployed |
| Archive | Deploy | draft or deprecated version |
| Suspend host | Manage | delivery and deploys stop; data stays |
| Purge cache | Manage | only the caller's tenant |

## 5. Logical View

| Layer | Content |
| --- | --- |
| Domain | AppHost, HtmlApp, AppVersion, AppFile, AppRoute, Deployment, TenantEntry, UserAccount, Role, LogEntry; value types (application names, version codes, file and route paths, Cache-Control); version state machine, deploy blockers, route resolution, content path, default caching, quotas, roles; message catalog (en/de) |
| Ports | driving: IManageAppHosts, IManageApps, IManageVersions, IManageAppFiles, IManageRoutes, IDeploymentHistory, IDeliverContent, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IHousekeeping, IAuditLog, INotifications, ISearch, statistics; driven: repositories, unit of work, IFileContentStore, IContentCache, IPasswordHasher, ITokenIssuer, IAuditTrail, IClock |
| Application | ResourceInteractor (generic create, change, delete) and the use cases ManageAppHosts, ManageApps (deploy, undeploy), ManageVersions, ManageAppFiles (ZIP), ManageRoutes, DeploymentHistory, ContentDelivery, ManageTenants, ManageRoles, Access, AuditLog, Housekeeping; notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB; file content stores (memory, filesystem, MongoDB); MemoryContentCache (LRU) |
| Infrastructure | configuration, security, tenant guard, language, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, files and content controllers, auth, health, tabler.io web UI, Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
| --- | --- | --- |
| SAP BTP Cloud Foundry (`mta.yaml`) | html-repository-srv, html-repository-approuter, XSUAA, user-provided config | MongoDB service (metadata and file contents, shared by all instances) |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite and files on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret, PersistentVolumeClaim | SQLite and files on the volume, or MongoDB for both |

## 7. Information View

| Entity | Key attributes | Relations |
| --- | --- | --- |
| TenantEntry | plan, status, limits (app hosts, applications, users) | owns all other entities (tenantId) |
| AppHost | name, plan, sizeLimitMb, status, statusMessage | 1 : n HtmlApp |
| HtmlApp | name, title, cloudService, visibility, status, activeVersionId, activeVersionCode, deployedAt | n : 1 AppHost; 1 : n AppVersion, AppRoute, Deployment |
| AppVersion | versionCode, entryPoint, status, fileCount, totalBytes, activatedAt | n : 1 HtmlApp; 1 : n AppFile |
| AppFile | path, contentType, size, sha256 | n : 1 AppVersion; bytes in the file content store under its id |
| AppRoute | source, target, authenticationType, cacheControl, priority, enabled | n : 1 HtmlApp |
| Deployment | operation, status, versionCode, previousVersionCode, fileCount, totalBytes, message | n : 1 HtmlApp |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |

Version states: `draft` → `active` | `archived`; `active` → `deprecated`; `deprecated` → `active` (rollback) | `archived`; `archived` is final.

## 8. Architecture Decisions

| # | Decision | Rationale |
| --- | --- | --- |
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | the same validation and authorization in every channel |
| AD-2 | Released versions are immutable; changes go into a copy | every deployment is reproducible; a rollback restores exactly what ran before; caches never go stale |
| AD-3 | Deploy is one unit of work that switches pointers, not files | no half-deployed application; rollback is as cheap as a deploy |
| AD-4 | Failed deploys are recorded, not only refused | the history explains why a release did not happen; notifications point to it |
| AD-5 | File metadata in the document store, bytes behind `IFileContentStore` | metadata gets the existing storages, queries and tenant purge; contents can move to object storage without touching the use cases |
| AD-6 | Content cache keyed by tenant, version and path behind `IContentCache` | immutable versions make invalidation unnecessary except for purges (suspend, delete, offboarding); a distributed cache can replace the memory one |
| AD-7 | Size limits per host checked on upload, copy and deploy | the limit holds even when content arrives through several channels |
| AD-8 | Multi tenancy through the tenant registry and the tenant of the token; XSUAA in `dedicated` mode | the same model as the other services of the platform; tenants never come from headers or parameters |
| AD-9 | Messages are stored as keys with arguments | notifications and errors read in English and German |
| AD-10 | Server-rendered web interface (Diet + tabler.io + htmx) next to the Fiori app | no build step and no client state; the same use cases and rights as REST |
| AD-11 | Four scopes (Read, Deploy, Manage, Admin) with implications | one model for XSUAA role templates, tokens and the rights matrix |
