# NAF v4 — Analytics Service

Architecture description of the analytics service along the views of the NATO Architecture Framework v4. The service manages data connections and analytic content (stories, dashboards, models, planning views, datasets) for many tenants. It is an independent implementation inspired by the feature areas of SAP Analytics Cloud.

## C1 — Capability Taxonomy

| Capability | Sub-capabilities |
|---|---|
| Connect data | define connections (Datasphere, HANA, S/4HANA, BW, OData, SQL, file), check connections, recheck regularly |
| Manage content | create stories, dashboards, models, planning views and datasets; folders, dimensions, measures, tags; copy |
| Publish content | publish, unpublish, archive, restore; visibility private / team / public; versions |
| Find and inform | central search, notifications (failing connections, unusable published assets, stale drafts, quotas, changes) |
| Control access | built-in login or XSUAA, users, roles, scopes Read < Publish < Manage + Admin, audit log |
| Serve tenants | onboard, suspend, resume, offboard; plans and quotas (connections, assets, users) |
| Keep files | per-tenant file storage linked to assets |

## C2 — Enterprise Vision

One service, three channels (Fiori app, web console, API/CLI), the same rules everywhere: every request passes the OData engine and the use cases, so validation, quotas, scopes and auditing do not depend on the channel.

## L2 — Logical Scenario

```mermaid
flowchart LR
  Modeler((Modeler)) -->|connections, drafts| SVC[Analytics service]
  Publisher((Publisher)) -->|publish / unpublish| SVC
  Viewer((Viewer)) -->|read published content| SVC
  Admin((Administrator)) -->|users, roles, tenants, audit| SVC
  SVC -->|checks definitions of| SRC[(Source systems)]
  AR[Approuter + XSUAA] --> SVC
  SVC --> DB[(memory · JSON file · SQLite · MongoDB)]
  SVC --> FS[(file storage)]
```

## L4 — Logical Activities

| Activity | Input | Output | Rule |
|---|---|---|---|
| Create connection | name, type, mode, address, authentication | connection (active) | unique name, quota, address syntax, technical user for basic/OAuth |
| Check connection | connection | ok / failed with reason | the type decides what the address must look like |
| Create asset | name, kind, folder, connection, dimensions, measures | draft | unique name per folder, quota |
| Publish asset | draft | published, version + 1 | usable connection; measures for models and planning views |
| Unpublish / archive / restore | asset | draft / archived / draft | archived assets are read-only |
| Housekeeping | tenants | checked connections, purged log | `connectionCheckSeconds`, `logRetentionDays` |
| Onboard tenant | id, plan, administrator | tenant with built-in roles | provider tenant and Admin only |

## L5 — Logical States

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> published: publish
  published --> draft: unpublish
  draft --> archived: archive
  published --> archived: archive
  archived --> draft: restore
```

Connections: `active` ⇄ `inactive` (by a user), `active` → `error` (failed check) → `active` (successful check).

## L7 — Logical Data Model

```mermaid
erDiagram
  TENANT ||--o{ CONNECTION : owns
  TENANT ||--o{ ASSET : owns
  TENANT ||--o{ USER : has
  TENANT ||--o{ ROLE : defines
  TENANT ||--o{ LOG_ENTRY : records
  CONNECTION ||--o{ ASSET : feeds
  ASSET ||--o{ STORED_FILE : documents
  USER }o--o{ ROLE : holds
```

Collections: `sac.connections`, `sac.assets`, `sac.tenants`, `sac.roles`, `sac.users`, `sac.logs`; files under `fileStorageDir/<tenant>/`.

## P1 — Resource Types

| Resource | Technology |
|---|---|
| Backend | D (dmd), vibe.d 0.10.7, uim-framework (OData v4 engine, document stores, JWT) |
| Frontend | SAP Fiori 3 / OpenUI5 1.120, i18n en/de |
| Web console | Diet templates, tabler.io, htmx |
| Approuter | @sap/approuter, XSUAA (`xs-security.json`) |
| Storage | memory, JSON file, SQLite, MongoDB |
| Runtime | Cloud Foundry (`mta.yaml`), containers (`Dockerfile`, `Containerfile`), Kubernetes (`k8s/`) |

## P2 — Resource Structure

```mermaid
flowchart TB
  subgraph BTP[SAP BTP / Cloud Foundry]
    AR[analytics-approuter] --> SRV[analytics-srv]
    AR --> UI[Fiori app /app]
    SRV --> X[(analytics-xsuaa)]
    SRV --> M[(analytics-mongodb)]
    SRV --> C[(analytics-config)]
  end
```

On Kubernetes: Deployment `analytics` (one replica with file or SQLite storage, more with MongoDB), Service on port 8112, PVC `analytics-data`, ConfigMap `analytics-config`, Secret `analytics-secret`.

## S — Security View

- Tokens: HS256 (built-in login, PBKDF2 passwords, lockout) or RS256 (XSUAA). The tenant always comes from the token.
- Scopes: Read < Publish < Manage, Admin separately; built-in roles Viewer, Publisher, Modeler, Administrator (role collections `Analytics*`).
- Tenant guard: suspended tenants get no access; the tenant registry is reachable from the provider tenant only.
- Console: HttpOnly SameSite=Strict cookie and CSRF token on every POST.
- Secrets (`jwtSecret`, `adminPassword`, `mongoUri`) come from the environment or `VCAP_SERVICES`, never from files in the repository; `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored.
- Every change, login, publication and file access is written to the audit log.
