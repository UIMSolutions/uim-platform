# NAF v4 Architecture Description — Datasphere Composer Service

| | |
|---|---|
| Architecture | UIM Datasphere Composer Service 3.0 |
| Scope | data providers and data products, source configurations and attribute mappings, unification rules, composition runs and customer profiles, identity and access, multi tenancy |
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

```text
Datasphere Composer
├── C1.1 Catalog
│   ├── data providers (system type, status, connection URL, region)
│   ├── data products with a typed schema (namespace, schema version, enabled)
│   └── source records (ingest as JSON, replace by external ID)
├── C1.2 Harmonization
│   ├── source configuration per data product (quality rank, timestamp, identifier mappings, disabled rules)
│   └── attribute mappings onto the profile with transformations and joins
├── C1.3 Identity Resolution
│   ├── unification rules by priority (deterministic, probabilistic with threshold)
│   ├── guards against wrong merges (unique, prevent merge)
│   ├── check with findings in English and German
│   └── composition runs: map, match, merge, survivorship
├── C1.4 Customer Profiles
│   ├── golden record per customer and its source records
│   └── housekeeping of runs (retention, the latest successful run is kept)
├── C1.5 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes, profile, password change
│   ├── role and right management (rights matrix, included rights)
│   └── audit log
├── C1.6 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (data products, runs per day, users)
├── C1.7 User Assistance
│   ├── central search, notifications, key figures
│   ├── help per page
│   ├── web UI with collapsible left (navigation) and right (details) sidebars
│   └── language (en/de), theme, density, start page
└── C1.8 File Storage
    ├── upload, download, folders, search, rename, delete
    └── checksums, size limit, tenant quota, removal on offboarding
```

### C2 – Enterprise Vision

- **Goal**: one trustworthy profile per customer from the records of many systems, with rules that a business user can read and change, and a check that explains why a source is left out.
- **Principles**:
  - The domain is free of frameworks.
  - REST, OData and the CLI share one model and the same use cases.
  - Every message is localized.
  - Tenants are isolated.
  - Every change is audited.
  - A run is deterministic: the same records and rules give the same profiles and the same profile IDs.
- **Limits**:
  - The service does not connect to the source systems itself. Records arrive by ingest (UI, REST or CLI).
  - A run composes in memory, with at most 10,000 records per ingest call.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Catalog | OData `Providers`, `Products`, `Records`, `IngestRecords`; REST `/providers`, `/data-products`, `/source-records`, `/data-products/{id}/ingest` | Fiori UI, integration jobs, CLI |
| S2 Harmonization | OData `Configs`, `Mappings`; REST `/source-configs`, `/attribute-mappings` | Fiori UI |
| S3 Identity resolution | OData `Rules`, `CheckComposition`, `StartRun`, `Runs`; REST `/unification-rules`, `/check`, `/composition-runs` | Fiori UI, schedulers, CLI |
| S4 Profiles | OData `Profiles`; REST `/customer-profiles` | Fiori UI, downstream systems |
| S5 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S6 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S7 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | shell header |
| S9 File storage | REST `/files`, `/files/{id}`, `/files/{id}/content`, `/files/folders`; web UI `/ui/files` | web UI, integration jobs |
| S10 Web UI | `/ui` (tabler.io + htmx): overview, files, users, roles & rights | users, administrators |
| S8 Operations | `/health`, `RunHousekeeping`, `PurgeLogs`, housekeeping worker | platform, operators |

### Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Maintain provider | name, system type, status | provider with its number of data products | Configure; names unique per tenant; no deletion while data products exist |
| Maintain data product | provider, name, schema | data product with record count and configuration | Configure; provider fixed after the create; product quota; deletion removes configuration, mappings and records |
| Maintain source configuration | data product, quality rank, timestamp, identifier mappings | configuration | Configure; one per data product |
| Maintain mapping | configuration, source and profile attribute, transformation | mapping | Configure; profile attribute from the fixed list; no duplicates |
| Ingest records | data product, JSON list, external ID attribute | number of records | Configure; at most 10,000 records; known external IDs are replaced |
| Check | data products (optional) | findings | Compose |
| Start run | name, data products (optional) | run with figures, findings and log | Compose; daily run quota; replaces the profiles of the tenant |
| Login | user, password, tenant | token with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, Admin |
| Upload file | content, name, folder, description | file with size, type and SHA-256 | Configure; `maxFileBytes`; tenant quota `fileQuotaBytes`; valid names and folders |
| Download file | file id | content | Read; the checksum must match |
| Switch right | role, right, on/off | role with normalized scopes | Admin; included rights follow; the Administrator role keeps every right; an administrator must remain |

## 4. Operational View

```text
[Browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [Datasphere Composer service] --> [MongoDB | SQLite | JSON file]
[Integration job / CLI] --records (JSON)--------> [Datasphere Composer service]
[Scheduler] --StartRun---------------------------> [Datasphere Composer service]
[Downstream system] <--profiles (OData/REST)----- [Datasphere Composer service]
```

Without the approuter the service serves the Fiori app under `/app` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse the catalog, rules, runs, profiles and key figures |
| Operator | Read, Compose | check and start runs |
| Modeler | Read, Compose, Configure | maintain the catalog, mappings, rules and records; demo content, housekeeping |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

### L4 – Logical Activities of a run

1. Plan: select the enabled data products of active providers that have an enabled configuration, and collect the findings.
2. Map every record: the mappings in sort order (joined with the delimiter), the transformations, then the identifier mappings; derive the full name from first and last name.
3. Match by the active rules in the order of their priority. A deterministic rule needs equal normalized values. A probabilistic rule needs a Levenshtein similarity of at least the threshold, compared only within blocks of the same first character.
4. Merge with union-find. A unique or prevent-merge rule refuses a merge.
5. Survivorship: for each attribute the value of the best quality rank wins, then the newest record (timestamp), then the record ID.
6. Replace the profiles of the tenant. The profile ID derives from the best record, so it stays stable from run to run.

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | DataProvider, DataProduct, UnificationRule, DataSourceConfig, AttributeMapping, SourceRecord, CustomerProfile, CompositionRun, TenantEntry, UserAccount, Role, LogEntry, StoredFile; composition checker, unifier, quotas, roles, rights; message catalog (en/de) |
| Ports | driving: IManageProviders, IManageProducts, IManageRules, IManageConfigs, IManageMappings, IManageRecords, ICompose, IProfiles, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IManageFiles, IHousekeeping, IAuditLog, INotifications, ISearch; driven: repositories, unit of work, IFileContentStorage, IPasswordHasher, ITokenIssuer, IAuditTrail, IClock |
| Application | ResourceInteractor (generic create, change, delete) and the catalog use cases, ManageRecordsUseCase, ComposeUseCase, ProfilesUseCase, AccessUseCase, ManageFilesUseCase, notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB; file content storages (memory, file system) |
| Infrastructure | configuration, security, tenant guard, language, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, web UI (Diet templates, tabler.io, htmx; texts en/de), Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | datasphere-composer-srv, datasphere-composer-approuter, XSUAA, user-provided config | MongoDB service |
| Container (`Containerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret | SQLite volume or MongoDB |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | plan, status, limits | owns all other entities (tenantId) |
| DataProvider | name, systemType, status | 1 : n DataProduct |
| DataProduct | name, namespace, schemaVersion, schema, enabled | n : 1 DataProvider; 1 : 0..1 DataSourceConfig; 1 : n SourceRecord |
| DataSourceConfig | qualityRank, timestamp field and format, identifierMappings, disabledRuleIds | 1 : n AttributeMapping |
| AttributeMapping | source attribute, profile attribute, transformation, delimiter, sortOrder | |
| SourceRecord | externalId, attributes (JSON object) | |
| UnificationRule | priority, model, identifierAttributes, matchThreshold, unique, triggerMerge, preventMerge | |
| CompositionRun | status, counts, findings, log | 1 : n CustomerProfile (of the latest run) |
| CustomerProfile | the 13 profile attributes, source products and records, mergedRecords | n : 1 CompositionRun |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |
| StoredFile | name, folder, description, contentType, size, checksum, storageKey | content in the file content storage |

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | the same validation and authorization in every channel |
| AD-2 | Runs are synchronous and replace all profiles | a profile always belongs to exactly one run; no partial states |
| AD-3 | Profile IDs derive from the best source record | links to a profile survive the next run as long as its records do |
| AD-4 | Findings are stored with code and arguments | the same run reads in English and German |
| AD-5 | Guard rules (unique, prevent merge) are applied while merging | a wrong merge is refused instead of being split again later |
| AD-6 | Survivorship by quality rank, then recency | the rank says which system owns an attribute; recency settles ties |
| AD-7 | Registry of tenants in the provider tenant | multi tenancy without a separate admin service |
| AD-8 | Built-in JWT login and XSUAA | runs on its own and behind the SAP BTP approuter |
| AD-9 | dmd as the compiler | uim-framework `~main` fails with ldc2 |
| AD-10 | Server-rendered web UI (Diet, tabler.io, htmx) beside the Fiori app | no build step; the templates are compiled into the binary; works without an approuter |
| AD-11 | Web session in an HttpOnly, SameSite=Strict cookie; rights read from the roles on every request; Origin check on writes | no token in JavaScript; changed rights apply at once; protection against cross-site request forgery |
| AD-12 | File metadata in the document store, content behind IFileContentStorage | one query model for every storage; content can move to object storage without touching the use cases |
