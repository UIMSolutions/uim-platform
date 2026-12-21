# NAF v4 Architecture Description — ABAP Compiler Service

| | |
|---|---|
| Architecture | UIM ABAP Compiler Service 3.0 |
| Scope | ABAP program repository, compiler pipeline, compilation jobs, identity and access, multi tenancy |
| Viewpoints | C1, C2 (capabilities), NSOV-1/2 (services), NOV-2/4 (operational), NLV, NPV, NIV, decisions |
| Status | Implemented (backend, Fiori UI, approuter, MTA) |

## 1. NAF v4 Grid Mapping

| NAF v4 viewpoint | Section | Main content |
|---|---|---|
| C1 Capability Taxonomy | 2 | what the service enables |
| C2 Enterprise Vision | 2 | goals and principles |
| S1/S3 Service Taxonomy and Interfaces (NSOV-1/2) | 3 | REST, OData v4, auth, CLI |
| L2 Logical Scenario / Node Connectivity (NOV-2) | 4 | users, approuter, service, storage |
| L4 Logical Activities / Roles (NOV-4) | 4 | scopes and roles |
| Lr Logical Resources (NLV) | 5 | hexagonal layers |
| P Physical Resources (NPV) | 6 | Cloud Foundry, containers, Kubernetes |
| L7 Logical Data Model (NIV) | 7 | entities and their relations |
| Ar Architecture Rationale | 8 | decisions |

## 2. Capability View (NCV)

### C1 – Capability Taxonomy

```
ABAP Compiler
├── C1.1 Program Repository
│   ├── maintain programs (8 program types, names, packages, original language)
│   ├── templates per program type, upload and download of source files
│   └── central search over names, titles and source
├── C1.2 Compilation
│   ├── lexical analysis (keywords, literals, string templates, comments)
│   ├── syntax analysis (statements, chained statements)
│   ├── semantic analysis (blocks, declarations, introductory statement, obsolete statements)
│   ├── code generation (intermediate code)
│   └── diagnostics in English and German
├── C1.3 Compilation Jobs
│   ├── history per program and for ad-hoc source
│   └── housekeeping (retention)
├── C1.4 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes, profile, password change
│   └── audit log
├── C1.5 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (programs, compilations per day, users)
└── C1.6 User Assistance
    ├── notifications, key figures
    ├── help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: ABAP sources can be checked and compiled outside an ABAP system: for training, code reviews, CI pipelines (the CLI exit code) and migration analyses that look for obsolete statements.
- **Principles**:
  - The domain (compiler, rules) is free of frameworks.
  - All adapters (REST, OData, CLI) share one EDM model and the same use cases.
  - Every message is localized.
  - Tenants are isolated.
  - Every change is audited.

## 3. Service View (NSV)

### NSOV-1 – Service Taxonomy

| Service | Interface | Consumers |
|---|---|---|
| S1 Program Management | OData `Programs`, REST `/programs` | Fiori UI, tools |
| S2 Compiler | OData action `Compile`, REST `/compile`, `/programs/{id}/compile`, `/programs/{id}/check` | Fiori UI, CI, CLI |
| S3 Job History | OData `Jobs`, REST `/jobs` | Fiori UI |
| S4 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S5 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S6 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | Fiori shell header |
| S8 File Storage | REST `/files`, console `/ui/files` | developers, CI |
| S9 Web Console | `/ui` (tabler.io + htmx, en/de) | developers, testers, administrators |
| S7 Operations | `/health`, `RunHousekeeping`, `PurgeLogs`, the housekeeping worker | platform, operators |

### NSOV-2 – Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Compile | programId, or sourceCode with programType and programName; checkOnly | job: status, diagnostics, intermediate code, figures | scope Compile; daily quota of the plan; source ≤ 512 KB |
| Maintain program | name, title, type, package, language, source | program with its compile state | scope Develop; name unique per tenant; program quota; a changed source resets the compile state |
| Login | user, password, tenant | JWT (HS256), scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Upload file | file, folder, programId, description | stored file with SHA-256 and MIME type | scope Develop; ≤ maxFileBytes; delete only by the uploader or Admin |
| Toggle right | role, scope | role with normalized scopes | scope Admin; Administrator keeps every scope; revoking drops the implying scopes |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, scope Admin |

## 4. Operational View (NOV)

### NOV-2 – Operational Node Connectivity

```
[Developer / Tester browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [ABAP compiler service] --> [MongoDB | SQLite | JSON file]
[CI pipeline / CLI] ------------------------------------------> [ABAP compiler service]
[Provider administrator] --> [Approuter] --> [service: Tenants, Users, Roles, Audit log]
```

Without the approuter (built-in login), the service serves the Fiori app under `/app` and issues its own tokens.

### NOV-4 – Roles

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse programs, jobs and key figures |
| Tester | Read, Compile | syntax checks and compilations, ad-hoc source |
| Developer | Read, Compile, Develop | maintain programs, demo content, housekeeping |
| Administrator | all, including Admin | users, roles, audit log; tenants in the provider tenant |

## 5. Logical View (NLV)

| Layer | Content |
|---|---|
| Domain | entities (AbapProgram, CompilationJob, TenantEntry, UserAccount, Role, LogEntry), Diagnostic, Token, enumerations, compiler services (lexer, parser, semantic analyser, code generator, pipeline), quotas, roles, message catalog (en/de) |
| Ports | driving: IManagePrograms, ICompile, IManageJobs, IHousekeeping, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IAuditLog, statistics, notifications, search; driven: repositories, unit of work, clock |
| Application | use cases, policies, demo data, notifications, search, statistics, DTOs |
| Persistence | document repositories and mappers over memory, JSON file, SQLite and MongoDB |
| Infrastructure | configuration (defaults → environment → VCAP_SERVICES), security (HS256/RS256), tenant guard, language middleware, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, Fiori file server, CLI |

## 6. Physical View (NPV)

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | abap-compiler-srv (binary buildpack), abap-compiler-approuter (Node.js), XSUAA, user-provided config | MongoDB service |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret | SQLite volume or MongoDB |

## 7. Information View (NIV)

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | id, plan, status, quotas | owns all other entities (tenantId) |
| AbapProgram | name, type, package, source, compileState, lastJobId | 1 : n CompilationJob |
| CompilationJob | status, checkOnly, diagnostics[], generatedCode[], figures | n : 1 AbapProgram (none for ad-hoc source) |
| UserAccount | id, roles, language, password hash, lock state | n : m Role |
| Role | scopes | |
| LogEntry | category, severity, eventType, subject, actor | |
| StoredFile | name, folder, mimeType, sizeBytes, sha256, uploadedBy | n : 1 AbapProgram (optional); bytes kept in the file storage port |

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | identical validation and authorization in every channel |
| AD-2 | Compiler as pure domain services with a pipeline | testable without I/O; reusable from the CLI and CI |
| AD-3 | Diagnostics stored with code and arguments, rendered per language | the same job reads in English and German |
| AD-4 | Own id types and TenantEntity mixin instead of uim-framework's | the upstream `~main` is mid-refactor (typed ids) |
| AD-5 | dmd as the build compiler | uim-framework `~main` fails with ldc2 |
| AD-6 | Built-in JWT login plus XSUAA | runs on its own and behind the SAP BTP approuter |
| AD-7 | Plans with quotas, the tenant registry in the provider tenant | multi tenancy without a separate admin service |
| AD-8 | Server-rendered tabler.io + htmx console next to the Fiori app | no Node build, works with the built-in login, same use cases and rights |
| AD-9 | File storage as its own driven port (memory / filesystem), separate from the document store | binary content stays out of JSON/SQLite/MongoDB records |
