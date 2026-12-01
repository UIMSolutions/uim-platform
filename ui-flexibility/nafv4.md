# NAF v4 Architecture Description — UIM UI Flexibility

> NATO Architecture Framework v4 description of the UIM UI Flexibility service 3.0: a flexibility service in the
> style of the SAPUI5 flexibility services of SAP BTP — registered SAPUI5 applications, UI changes in layers,
> view variants, drafts and versions of the key user adaptation, end-user personalization and the flex data of
> an app — with identity and access management (users, roles, JWT or SAP XSUAA), English and German, a D/vibe.d
> backend with four storages and an SAP Fiori 3 / OpenUI5 frontend.

---

## 1. Grid mapping

| NAF v4 viewpoint | Subject | Section |
|---|---|---|
| C1 Capability Taxonomy · C2 Enterprise Vision | what the service is able to do and why | §2 |
| C4 Standard Processes / L4 Logical Activities | register, adapt, publish, personalize, consume, administrate, log on | §3 |
| S1 Service Taxonomy · S4 Service Functions | OData, REST, flex data, auth, worker, CLI, GUI | §4 |
| L2 Logical Scenario · L3 Node Interactions | operational nodes and information flows | §5 |
| L7 Logical Data Model | entities and relations | §6 |
| P1 Resource Types · P2 Resource Structure | software components and layers | §7 |
| P4 Resource Functions / P5 Resource Connectivity | deployment | §8 |
| A8 Standards Profile | standards and technologies | §9 |
| Cr Security / constraints | authentication, authorization, audit, data protection | §10 |
| Ar Architecture decisions | decisions and rationale | §11 |

---

## 2. Capability viewpoint

### C1 — Capability taxonomy

```text
C0 UI Flexibility
├── C1 Application registry
│   ├── C1.1 Register SAPUI5 apps by flex reference (component name, namespace, version, owner)
│   ├── C1.2 Status and validity period decide whether an app is served
│   └── C1.3 Switch key user adaptation and personalization per app
├── C2 Layered UI changes
│   ├── C2.1 Delivered layers: VENDOR, PARTNER, CUSTOMER_BASE (developers)
│   ├── C2.2 CUSTOMER layer: key user adaptation (rename, hide, move, add fields, …)
│   └── C2.3 USER layer: personal changes of one end user
├── C3 Variant management
│   ├── C3.1 Views of filter bars, tables, charts, pages, dialogs
│   ├── C3.2 Public / private visibility, one default per control and owner
│   └── C3.3 Apply automatically (execute on select)
├── C4 Versioning of the key user adaptation
│   ├── C4.1 Draft as a copy of the active version; draft preview
│   ├── C4.2 Activation with version numbers; reactivation of earlier versions
│   └── C4.3 Discard drafts; retention of inactive versions
├── C5 Personalization
│   ├── C5.1 Settings per control and aspect (columns, sort, filter, group, layout)
│   └── C5.2 Reset the personalization of a user for an app
├── C6 Flex data
│   └── C6.1 Effective content per user in apply order, with ETag (HTTP caching)
├── C7 Identity and access management
│   ├── C7.1 Built-in login: users, salted password hashes, temporary locks, JWT
│   ├── C7.2 Roles as sets of scopes; six built-in roles; SAP XSUAA role templates
│   ├── C7.3 Own profile: display name, e-mail, language; password change
│   └── C7.4 Audit log with retention
├── C8 Internationalization
│   └── C8.1 English and German: UI texts, business messages, per user language
└── C9 Operations
    ├── C9.1 Storage choice: memory, JSON file, SQLite, MongoDB
    ├── C9.2 KPIs (statistics), health, structured logging
    └── C9.3 CLI and desktop GUI on the same storage
```

### C2 — Enterprise vision

Business users adapt standard SAPUI5 apps without development: key users shape an app for everybody in a safe
draft, a publisher activates it as a numbered version (and can go back), end users keep their own views and
settings. The service is the single source of the flex data for many apps and tenants, runs stand-alone
(container, Kubernetes) or on SAP BTP, and speaks the language of its users.

---

## 3. Processes (C4 / L4)

| Process | Actor (scope) | Steps |
|---|---|---|
| Register application | Manager (`Manage`) | create application → set validity, switches → deliver VENDOR/PARTNER content |
| Adapt | Key user (`Adapt`) | create CUSTOMER change / variant → draft opens as copy of the active version → edit → preview flex data with `?draft=true` |
| Publish | Publisher (`Publish`) | review draft → ActivateVersion (title) → previous version inactive; or reactivate an inactive version |
| Discard | Key user (`Adapt`) | DiscardDraft → draft and its content removed |
| Personalize | End user (`Personalize`) | save settings, personal views and changes → reset per app |
| Consume | SAPUI5 app (`Read`) | GET flex data → apply in layer order → revalidate with `If-None-Match` |
| Administrate | Administrator (`Admin`) | users (roles, language, lock / unlock), roles (scopes), audit log, purge |
| Log on | every user | login dialog → JWT → language of the profile → expiry → log on again |

---

## 4. Service viewpoint (S1 / S4)

| Service | Interface | Functions |
|---|---|---|
| S1 OData v4 | `/odata/v4/ui-flexibility` | CRUD of Applications, Changes, Variants, Versions, Personalizations, Users, Roles; LogEntries, Statistics; actions OpenDraft, DiscardDraft, ActivateVersion, ResetPersonalization, LoadFlexData, UnlockUser, PurgeLogs, SeedDemoData; `$metadata` with Fiori UI annotations; `$batch` |
| S2 REST | `/api/v1/flexibility` | the same resources and operations, content of an application, statistics, capabilities |
| S3 Flex data | `GET /api/v1/flexibility/flex/data/{app}` | effective changes, variants and personalization per user; ETag / 304; draft preview |
| S4 Authentication | `/auth/config, login, me, password, logout` | built-in login (JWT), own profile and language |
| S5 Health | `/health` | liveness / readiness, storage, security mode, worker counters |
| S6 Housekeeping | timer | audit log retention per worker tenant |
| S7 CLI | `uim-ui-flexibility-cli` | entity commands, seed, versions, activate, discard, flex-data, reset, logs, token, passwd, unlock |
| S8 Desktop GUI | `uim-ui-flexibility-gui` | model driven entity browser and action runner (GtkD) |
| S9 Fiori app | `/app` (local) or approuter | overview (KPIs), applications, application detail (versions, changes, variants, personalization, flex data), my personalization, users and roles; EN/DE |

---

## 5. Logical / operational viewpoint (L2 / L3)

```text
 [Key user]──┐                                   ┌──[SAPUI5 apps]
 [Publisher]─┤   HTTPS + JWT (Accept-Language)   │   GET flex data (ETag)
 [End user]──┼──► Fiori app ──► Approuter* ──► UI Flexibility service ◄──┘
 [Manager]───┤                    │                 │        │
 [Admin]─────┘                 XSUAA*        Storage      Audit log / structured log
                                               (memory | file | SQLite | MongoDB)
 [Operator] ── CLI / GUI ────────────────────────► same storage
                                                  * on SAP BTP
```

| Flow | From → to | Content | Protection |
|---|---|---|---|
| F1 | user → Fiori app → service | OData / REST requests | Bearer JWT (HS256 built-in or RS256 XSUAA), CSRF behind the approuter |
| F2 | SAPUI5 app → service | flex data | Bearer JWT, scope Read, ETag |
| F3 | user → `/auth/login` | user name, password | TLS, PBKDF2 verification, temporary lock |
| F4 | service → storage | records (JSON documents) | file permissions / database credentials (masked in diagnostics) |
| F5 | service → log | audit entries | no passwords, no contents |

---

## 6. Logical data model (L7)

| Entity | Key | Main attributes | Relations |
|---|---|---|---|
| FlexApplication | flex reference | name, namespace, appVersion, owner, status, adaptationEnabled, personalizationEnabled, validFrom/To | 1:n changes, variants, versions, personalizations |
| FlexChange | id | layer, changeType, selector, controlType, content (JSON), dependentSelectors | → application; CUSTOMER → version; USER → user |
| FlexVariant | id | persistencyKey, variantType, name, content, layer, visibility, isDefault, executeOnSelect | → application; CUSTOMER → version; USER → user |
| FlexVersion | id | versionNumber, title, status (draft, active, inactive), basedOn, activatedAt/By | → application; 1:n CUSTOMER changes and variants |
| FlexPersonalization | id (unique: app, user, control, aspect) | scope, aspect, content | → application, user |
| UserAccount | user name | displayName, email, language, passwordHash, roles, locked, failedLogins, lockedUntil | n:m roles |
| Role | id | name, scopes, builtIn | n:m users |
| LogEntry | id | category, severity, eventType, subject, message, details | — |

All records carry `tenantId`, `createdAt/By`, `updatedAt/By`; every collection is partitioned by tenant.

---

## 7. Resource viewpoint (P1 / P2)

| Layer | Components |
|---|---|
| Domain | entities, typed ids, `Caller`, scopes, layers, roles, flex data assembly, `FlexibilityException` + message catalog (en, de) |
| Ports | `IManageApplications/Changes/Variants/Versions/Personalizations`, `IFlexDataService`, `IAuthenticate`, `IManageUsers/Roles`, `IAuditLog`, repositories, unit of work, clock, credentials, audit trail |
| Application | use cases (`ResourceInteractor` with visibility and layer authorization), statistics, capabilities, demo content |
| Persistence | `DocumentRepository` ×8, entity ↔ record mapping derived at compile time, storages: memory, JSON file, SQLite (`etc.c.sqlite3`), MongoDB (`vibe.db.mongo`) |
| Infrastructure | configuration (defaults → file → env → VCAP), security (PBKDF2-SHA256, HS256 issuer, XSUAA RS256 verifier), i18n (task local language), logging, monitoring, housekeeping worker, composition root |
| Presentation | `FlxODataEngine` (localized errors) for OData, REST, CLI, GUI; auth, health, web (Fiori app) |
| Frontend | OpenUI5 1.120, sap_fiori_3, views Overview, Applications, ApplicationDetail, Personalization, Admin; fragments; models (session, formatter, dialogs); i18n en/de; QUnit and OPA5 tests |

---

## 8. Physical deployment (P4 / P5)

### SAP BTP (Cloud Foundry) — `mta.yaml`

- `ui-flexibility-srv` (binary buildpack): server + CLI, `UIFLEX_STORAGE=mongodb`, health check `/health`.
- `ui-flexibility-approuter`: serves the Fiori app, XSUAA login, forwards the token, CSRF.
- Resources: XSUAA (`xs-security.json`: six scopes, six role templates, role collections), MongoDB service,
  user-provided `ui-flexibility-config` for runtime overrides.

### Kubernetes — `k8s/`

ConfigMap (storage, auth mode, language), Secret (`jwtSecret`, `adminPassword`, `mongoUri`), Deployment
(non-root, read-only root file system, probes on `/health`), PVC for SQLite (one replica) — or MongoDB and
several replicas.

### Container

`backend/Dockerfile` / `Containerfile`: ldc2 build stage, Ubuntu runtime with `libsqlite3`, server + CLI +
frontend, volume `/data`, health check.

---

## 9. Standards profile (A8)

| Area | Standard / technology |
|---|---|
| UI | SAP Fiori 3 design, OpenUI5 1.120 (sap.m, sap.f, sap.tnt, sap.ui.layout, sap.ui.codeeditor) |
| API | OData v4 (CSDL, JSON format, `$batch`, UI vocabulary annotations), REST/JSON |
| Flex content | SAPUI5 flexibility change and variant file structure (fileName, layer, selector, content, namespace) |
| Security | JWT (RFC 7519) HS256 / RS256, OAuth 2.0 password grant style login, PBKDF2 (RFC 8018) with HMAC-SHA256, SAP XSUAA |
| HTTP | ETag / If-None-Match (RFC 9110), Accept-Language / Content-Language |
| i18n | BCP 47 language tags (en, de), Java properties bundles |
| Persistence | JSON, SQLite 3 (WAL), MongoDB (BSON) |
| Platform | D (dmd, ldc2), dub, vibe.d 0.10, uim-framework 26.11, Cloud Foundry MTA, Kubernetes, OCI containers |

---

## 10. Security and constraints

- **Authentication:** built-in login (`jwt`) or XSUAA; `open` only for development (warned in the UI).
- **Authorization in depth:** entity set scope (OData engine) → layer scope and owner (use cases) → draft
  status; the trusted `Caller` only for local adapters (CLI, GUI, worker).
- **Personal data:** USER layer content and personalization are visible to their owner (and administrators);
  deleting a user deletes the user's personalization.
- **Credentials:** salted PBKDF2 hashes, rehash on login after raising the iterations, constant time comparison,
  equal answers for unknown users and wrong passwords, temporary locks, password policy; `jwtSecret` ≥ 32
  characters; secrets and MongoDB credentials masked in `config` output.
- **Administration:** at least one unlocked administrator always remains; built-in roles cannot be deleted; the
  Administrator role keeps all scopes.
- **Audit:** every security relevant and content changing event is logged with actor and subject, without
  passwords or contents; retention `logRetentionDays`.
- **Limits:** request size, JSON content size, changes per application, kept inactive versions.

---

## 11. Architecture decisions

| # | Decision | Rationale |
|---|---|---|
| AD1 | Hexagonal architecture with one OData engine driving OData, REST, CLI and GUI | one place for validation, authorization and answers |
| AD2 | Versions as snapshots (draft = copy of the active version) | simple semantics: any change of the draft is safe; reactivation is a status switch |
| AD3 | Layer authorization in the use cases with a `Caller` value object | the required scope depends on the data (layer, owner), not only on the endpoint |
| AD4 | Message keys + catalog in the domain, rendered per request language (task local) | consistent English/German messages for every adapter without leaking framework concerns into the use cases |
| AD5 | Document store port with four implementations and a unit of work | memory/file for development, SQLite for single nodes with transactions, MongoDB for scale-out |
| AD6 | Built-in JWT login compatible with XSUAA claims | the same scope checks stand-alone and on SAP BTP |
| AD7 | Flex data as REST with ETag | SAPUI5 apps load it at every start; 304 keeps it cheap |
| AD8 | uim-framework 26.11.3 (`uim.service`) instead of the local `service` package | the framework now ships the generic OData engine, stores and security |
