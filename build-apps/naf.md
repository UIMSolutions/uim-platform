# NAF v4 Architecture Description — Build Apps Service

| | |
|---|---|
| Architecture | UIM Build Apps Service 3.0 |
| Scope | low-code applications, checks, builds and releases, project members, identity and access, multi tenancy |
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
Build Apps
├── C1.1 Application Design
│   ├── applications (type, version, languages, theme, variables, lifecycle)
│   ├── pages with a component tree, start page and routes
│   ├── palette of UI components, shared in the tenant
│   ├── data entities, connections, logic flows
│   └── project members with project roles
├── C1.2 Build and Release
│   ├── check with findings in English and German
│   ├── build per target (web, iOS, Android): a JSON bundle of the definition
│   ├── deploy and withdraw
│   └── housekeeping (retention)
├── C1.3 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes, profile, password change
│   └── audit log
├── C1.4 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (applications, builds per day, users)
└── C1.5 User Assistance
    ├── central search, notifications, key figures
    ├── help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: teams describe an application as data, find mistakes before a release and know which build is released.
- **Principles**: the domain is free of frameworks; REST, OData and CLI share one model and the same use cases; every message is localized; tenants are isolated; secrets are write-only; every change is audited.
- **Limits**: a build bundles the definition. It does not generate native packages, and a deployment is a record, not a file transfer.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Application design | OData `Applications`, `Pages`, `Components`, `DataEntities`, `Connections`, `Flows`, `Members`; REST `/applications` … | Fiori UI, tools |
| S2 Check and build | OData `CheckApplication`, `StartBuild`; REST `/applications/{id}/check`, `/applications/{id}/build` | Fiori UI, CI, CLI |
| S3 Release | OData `DeployBuild`, `WithdrawBuild`; REST `/app-builds/{id}/deploy`, `/withdraw`, `/artifact` | Fiori UI, CI, runtimes |
| S4 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S5 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S6 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | shell header |
| S7 Operations | `/health`, `RunHousekeeping`, `PurgeLogs`, housekeeping worker | platform, operators |

### Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Maintain application | attributes, JSON documents | application with build state and own rights | Design and editor; names unique per tenant; application quota; archived applications are read only |
| Maintain connection | type, address or destination, credentials | connection, `hasCredentials` | credentials sealed; secrets in addresses and headers refused |
| Start build | application, target, version | build with findings, log, bundle | Build and tester; target fits the type; daily quota |
| Deploy build | build, address | released build | Design and editor; succeeded builds only; one released build per target |
| Login | user, password, tenant | token with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, Admin |

## 4. Operational View

```
[Browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [Build Apps service] --> [MongoDB | SQLite | JSON file]
[CI pipeline / CLI] -----------------------------> [Build Apps service]
[Application runtime] --bundle (JSON)------------> [Build Apps service]
```

Without the approuter the service serves the Fiori app under `/app` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse applications, builds and key figures |
| Tester | Read, Build | check and build |
| Developer | Read, Build, Design | design, deploy, demo content, housekeeping |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

Inside an application the project role (owner, editor, tester, viewer) counts as well.

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | Application, Page, UIComponent, DataEntity, DataConnection, LogicFlow, AppBuild, ProjectMember, TenantEntry, UserAccount, Role, LogEntry; application checker, bundler, quotas, roles; message catalog (en/de) |
| Ports | driving: IManageApplications, IManagePages … IBuild, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IHousekeeping, IAuditLog, INotifications, ISearch; driven: repositories, unit of work, ISecretCipher, IPasswordHasher, ITokenIssuer, IAuditTrail, IClock |
| Application | ResourceInteractor (generic create, change, delete) and its use cases, BuildUseCase, AccessUseCase, notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB |
| Infrastructure | configuration, security, secret cipher, tenant guard, language, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | build-apps-srv, build-apps-approuter, XSUAA, user-provided config | MongoDB service |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret | SQLite volume or MongoDB |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | plan, status, limits | owns all other entities (tenantId) |
| Application | name, appType, status, version, buildState, owner | 1 : n Page, DataEntity, DataConnection, LogicFlow, ProjectMember, AppBuild |
| Page | route, pageType, componentTree, isStartPage | uses UIComponent by id; 1 : n LogicFlow |
| UIComponent | category, status, properties | shared in the tenant |
| DataEntity | fields, primaryKey | |
| DataConnection | connectionType, address or destination, sealed credentials | |
| LogicFlow | trigger, nodes, connections | n : 1 Page (optional) |
| AppBuild | buildTarget, buildStatus, deployStatus, findings, bundle, log | |
| ProjectMember | userId, role, status | |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | the same validation and authorization in every channel |
| AD-2 | Builds run synchronously and bundle the definition | takes milliseconds; no pending states that nothing would ever finish |
| AD-3 | Findings are stored with code and arguments | the same build reads in English and German |
| AD-4 | Scopes and project roles must both allow a change | tenant-wide duties and project teams stay separate |
| AD-5 | Credentials are write-only and sealed | a bundle, a row or a log can never leak them |
| AD-6 | Published only by deploying a build | the status always matches a release |
| AD-7 | Registry of tenants in the provider tenant | multi tenancy without a separate admin service |
| AD-8 | Built-in JWT login and XSUAA | runs on its own and behind the SAP BTP approuter |
| AD-9 | dmd as the compiler | uim-framework `~main` fails with ldc2 |
