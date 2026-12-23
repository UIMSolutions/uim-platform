# NAF v4 — Document Management Service (DMS integration)

This document describes the architecture of the document management service, using the views of the NATO Architecture Framework v4. The service manages, for many tenants:

- content repositories, which it manages itself or connects through CMIS;
- folder trees;
- documents with versions, check-out / check-in and a lifecycle;
- the permissions on all of them.

It is an independent implementation modelled on the feature areas of SAP Document Management Service.

## C1 — Capability Taxonomy

| Capability | Sub-capabilities |
|---|---|
| Provide repositories | managed repositories; connected ones (SharePoint, Google Workspace, OpenText, S/4HANA DMS, other CMIS); checks and regular rechecks; capacity, MIME types, versioning, default repository |
| Organize content | folder trees (32 levels), paths, folder types, read-only and system folders |
| Manage documents | metadata (type, confidentiality, language, tags, validity); content upload and download |
| Version documents | check-out / cancel / check-in; minor and major versions; version history and download |
| Govern the lifecycle | draft → active → obsolete, archive / restore, expiry by *valid to* |
| Control access | built-in login or XSUAA; users, roles; scopes Read < Write < Manage + Admin; permissions with inheritance and expiry; audit log |
| Find and inform | central search, notifications (failing repositories, capacity, expiring and expired documents, long check-outs, quotas, changes) |
| Serve tenants | onboard, suspend, resume, offboard; plans and quotas (repositories, documents, users) |

## C2 — Enterprise Vision

One service has three channels: the Fiori app, the web console, and the API with its CLI. The same rules apply in all of them.

Every request passes the OData engine and the use cases. Validation, quotas, scopes, document permissions and auditing therefore do not depend on the channel.

## L2 — Logical Scenario

```mermaid
flowchart LR
  Editor((Editor)) -->|folders, documents, upload, check-out / check-in| SVC[DMS service]
  Manager((Manager)) -->|repositories, permissions, archive| SVC
  Viewer((Viewer)) -->|read and download| SVC
  Admin((Administrator)) -->|users, roles, tenants, audit| SVC
  SVC -->|checks the configuration of| CMIS[(CMIS repositories)]
  AR[Approuter + XSUAA] --> SVC
  SVC --> DB[(memory · JSON file · SQLite · MongoDB)]
  SVC --> FS[(content and file storage)]
```

## L4 — Logical Activities

| Activity | Input | Output | Rule |
|---|---|---|---|
| Create repository | name, type, address, CMIS version, technical user, capacity | repository (active; the first one is the default) | unique name, quota; connected repositories need https, a CMIS version and a technical user |
| Check repository | repository | ok / failed with reason | inactive, no address, no https, no CMIS version, no credential |
| Create folder | repository, parent, name | folder with path and depth | unique name per parent, no cycles, at most 32 levels |
| Create document | repository (or the default), folder, metadata | draft 1.0 without content | unique name per folder, document quota, writable repository |
| Upload content | file | new minor version, or the working copy while checked out | MIME types and capacity of the repository; not archived; not checked out by another user |
| Check out / cancel | document | reserved / working copy discarded | one user at a time; managers may cancel for others |
| Check in | comment, major? | version x.y+1 or (x+1).0 | only the user who checked it out |
| Activate / obsolete | document | active / obsolete | activation needs content and no open check-out |
| Archive / restore | document | archived (read-only) / draft | Manage |
| Grant permission | target, principal, level, valid to | access control entry | one entry per target and principal; the target is fixed |
| Housekeeping | tenants | rechecked repositories, obsolete expired documents, removed expired permissions, purged log | `repositoryCheckSeconds`, `logRetentionDays` |
| Onboard tenant | id, plan, administrator | tenant with built-in roles | provider tenant and Admin only |

## L5 — Logical States

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> active: activate (content, not checked out)
  active --> obsolete: obsolete / valid to passed
  obsolete --> active: activate
  draft --> archived: archive
  active --> archived: archive
  obsolete --> archived: archive
  archived --> draft: restore
```

The check-out is a separate state of a document:

```mermaid
stateDiagram-v2
  [*] --> available
  available --> checkedOut: check out
  checkedOut --> checkedOut: upload (working copy)
  checkedOut --> available: check in (new version)
  checkedOut --> available: cancel (last version restored)
```

Repositories: `active` ⇄ `maintenance` ⇄ `inactive`. Only an active repository can be written to. A failed check records `lastError` and raises a notification.

## L7 — Logical Data Model

```mermaid
erDiagram
  TENANT ||--o{ REPOSITORY : owns
  REPOSITORY ||--o{ FOLDER : contains
  FOLDER ||--o{ FOLDER : parent_of
  REPOSITORY ||--o{ DOCUMENT : contains
  FOLDER ||--o{ DOCUMENT : holds
  DOCUMENT ||--o{ DOCUMENT_VERSION : has
  DOCUMENT ||--o| STORED_FILE : current_content
  DOCUMENT_VERSION ||--|| STORED_FILE : content
  PERMISSION }o--|| REPOSITORY : on
  PERMISSION }o--o| FOLDER : on
  PERMISSION }o--o| DOCUMENT : on
  TENANT ||--o{ USER : has
  TENANT ||--o{ ROLE : defines
  TENANT ||--o{ LOG_ENTRY : records
  USER }o--o{ ROLE : holds
```

- **Collections**: `dms.repositories`, `dms.folders`, `dms.documents`, `dms.versions`, `dms.permissions`, `dms.tenants`, `dms.roles`, `dms.users`, `dms.logs`.
- **Content**: files under `fileStorageDir/<tenant>/documents/<document id>/`.

## P1 — Resource Types

| Resource | Technology |
|---|---|
| Backend | D (dmd), vibe.d 0.10.7, uim-framework (OData v4 engine, document stores, JWT) |
| Frontend | SAP Fiori 3 / OpenUI5 1.120, i18n en/de |
| Web console | Diet templates, tabler.io, htmx |
| Approuter | @sap/approuter, XSUAA (`xs-security.json`) |
| Storage | memory, JSON file, SQLite, MongoDB; content on the file system |
| Runtime | Cloud Foundry (`mta.yaml`), containers (`Dockerfile`, `Containerfile`), Kubernetes (`k8s/`) |

## P2 — Resource Structure

```mermaid
flowchart TB
  subgraph BTP[SAP BTP / Cloud Foundry]
    AR[dms-integration-approuter] --> SRV[dms-integration-srv]
    AR --> UI[Fiori app /app]
    SRV --> X[(dms-integration-xsuaa)]
    SRV --> M[(dms-integration-mongodb)]
    SRV --> C[(dms-integration-config)]
  end
```

On Kubernetes:

- Deployment `dms-integration`: one replica with file or SQLite storage, more with MongoDB.
- Service on port 8109.
- PVC `dms-integration-data`.
- ConfigMap `dms-integration-config` and Secret `dms-integration-secret`.

## S — Security View

- **Tokens**: HS256 for the built-in login (PBKDF2 passwords, lockout) or RS256 for XSUAA. The tenant always comes from the token.
- **Scopes**: Read < Write < Manage, with Admin separate.
  - Built-in roles: Viewer, Editor, Manager and Administrator.
  - Role collections: DmsViewer, DmsEditor, DmsManager and DmsAdministrator.
- **Document access**:
  - Confidential and strictly confidential documents are visible only to their creator, to Manage, and to principals with an applicable permission.
  - A permission applies on the document itself, or on its folder chain up to a folder that stops inheritance, or on the repository.
  - Hidden documents answer "not found". They do not appear in lists, search or notifications.
- **Tenant guard**: suspended tenants get no access. The tenant registry is reachable from the provider tenant only.
- **Console**: HttpOnly SameSite=Strict cookie, and a CSRF token on every POST.
- **Secrets**: `jwtSecret`, `adminPassword` and `mongoUri` come from the environment or `VCAP_SERVICES`, never from files in the repository. `approuter/default-env.json` and `k8s/secret.yaml` are git-ignored.
- **Audit log**: every change, login, check-out / check-in, upload and download is recorded.
