# NAF v4 Architecture Description — Private Link Service

| | |
|---|---|
| Architecture | UIM Private Link Service 3.0 |
| Scope | service instances, private endpoints and their approval, bindings of applications, identity and access, multi tenancy |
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
Private Link
├── C1.1 Connectivity
│   ├── service instances per resource of Azure, AWS or Google Cloud (resource ID, region, plan, labels)
│   ├── private endpoints: request, approve (private IP, host name, port), reject, state changes
│   ├── state of an instance derived from its endpoints; suspend and resume
│   └── resolve the address of an instance
├── C1.2 Consumption
│   ├── bindings of applications with credentials (host name, address, port)
│   ├── revoke
│   └── housekeeping of revoked bindings (retention)
├── C1.3 Identity and Access
│   ├── built-in login (JWT, PBKDF2, lockout) or SAP BTP XSUAA
│   ├── users, roles, scopes (Read, Bind, Manage, Admin), profile, password change
│   └── audit log
├── C1.4 Multi Tenancy
│   ├── tenant registry (onboard, suspend, offboard)
│   └── plans and quotas (service instances, active bindings, users)
└── C1.5 User Assistance
    ├── central search, notifications, key figures
    ├── help per page
    └── language (en/de), theme, density, start page
```

### C2 – Enterprise Vision

- **Goal**: applications reach services of other clouds over private addresses only, and everyone can see which connection is requested, approved, ready or broken.
- **Principles**: the domain is free of frameworks; REST, OData and CLI share one model and the same use cases; every message is localized; tenants are isolated; every change is audited.
- **Limits**: the service keeps the records and the workflow of private connections. It does not call the APIs of the cloud providers; the approval brings the address the provider assigned.

## 3. Service View

| Service | Interface | Consumers |
|---|---|---|
| S1 Instances | OData `ServiceInstances`, `SuspendInstance`, `ResumeInstance`, `ResolveInstance`; REST `/service-instances` … | Fiori UI, tools, CLI |
| S2 Endpoints | OData `PrivateEndpoints`, `ApproveEndpoint`, `RejectEndpoint`, `SetEndpointStatus`; REST `/private-endpoints` … | Fiori UI, network administrators, automation |
| S3 Bindings | OData `ServiceBindings`, `RevokeBinding`; REST `/service-bindings` …, `/service-instances/{id}/resolve` | Fiori UI, application runtimes, CI |
| S4 Identity | `/auth/*`, OData `Users`, `Roles`, `LogEntries` | Fiori UI, administrators |
| S5 Tenancy | OData `Tenants` (provider tenant) | provider administrators |
| S6 Assistance | REST `/notifications`, `/search`, `/statistics`, `/capabilities` | shell header |
| S7 Operations | `/health`, `RunHousekeeping`, `PurgeLogs`, housekeeping worker | platform, operators |

### Service Definitions

| Service | Input | Output | Rules |
|---|---|---|---|
| Create instance | name, provider, resource ID, region, plan | instance with derived state | Manage; names unique per tenant; resource ID in the format of the provider; instance quota |
| Request endpoint | instance, name, optional address | endpoint `pendingAcceptance` | Manage; provider and region from the instance; standard plan: one endpoint |
| Approve endpoint | endpoint, private IP, host name, port | endpoint `approved` | Manage; only from `pendingAcceptance`; private address ranges only |
| Change endpoint state | endpoint, state | endpoint | Manage; transitions of the state machine (section 7) |
| Bind application | instance, application | binding with credentials | Bind; instance ready and not suspended; one active binding per application and instance; binding quota |
| Login | user, password, tenant | token with scopes | lockout after `maxFailedLogins`; suspended tenants refused |
| Onboard tenant | id, name, plan, administrator | tenant with quotas | provider tenant, Admin |

## 4. Operational View

```
[Browser] --HTTPS--> [Approuter (XSUAA)] --JWT--> [Private Link service] --> [MongoDB | SQLite | JSON file]
[Automation / CLI] ------------------------------> [Private Link service]
[Application runtime] --resolve / binding--------> [Private Link service]
```

Without the approuter the service serves the Fiori app under `/app` and issues its own tokens.

| Role | Scopes | Activities |
|---|---|---|
| Viewer | Read | browse instances, endpoints, bindings and key figures; resolve |
| Developer | Read, Bind | bind applications, revoke bindings |
| NetworkAdministrator | Read, Bind, Manage | instances and endpoints, approval workflow, suspend, demo content, housekeeping |
| Administrator | all | users, roles, audit log; tenants in the provider tenant |

Scenario: a network administrator creates the instance `orders-db` for an Azure SQL server and requests an endpoint. The owner of the server approves it in Azure; the administrator records the approval with `10.20.4.12`, the host name and port 1433, then sets the endpoint to ready. A developer binds `orders-service`, which reads its credentials. When the connection breaks, the endpoint is set to disconnected and the users of its bindings see a notification.

## 5. Logical View

| Layer | Content |
|---|---|
| Domain | ServiceInstance, PrivateEndpoint, ServiceBinding, TenantEntry, UserAccount, Role, LogEntry; network value types (private IPv4/IPv6, host names, ports, resource IDs per provider); endpoint state machine, derived instance state, endpoint resolution, quotas, roles; message catalog (en/de) |
| Ports | driving: IManageInstances, IManageEndpoints, IManageBindings, IManageTenants, IAuthenticate, IManageUsers, IManageRoles, IHousekeeping, IAuditLog, INotifications, ISearch, statistics; driven: repositories, unit of work, IPasswordHasher, ITokenIssuer, IAuditTrail, IClock |
| Application | ResourceInteractor (generic create, change, delete) and the use cases ManageInstances, ManageEndpoints, ManageBindings, ManageTenants, ManageRoles, Access, AuditLog, Housekeeping; notifications, search, statistics, demo data |
| Persistence | document repositories and compile-time mappers over memory, JSON file, SQLite and MongoDB |
| Infrastructure | configuration, security, tenant guard, language, logging, metrics, housekeeping worker, container |
| Presentation | OData v4 engine with EDM model, REST, auth, health, Fiori file server, CLI |

## 6. Physical View

| Target | Units | Storage |
|---|---|---|
| SAP BTP Cloud Foundry (`mta.yaml`) | private-link-srv, private-link-approuter, XSUAA, user-provided config | MongoDB service |
| Container (`backend/Dockerfile`) | one image with service, CLI and Fiori app | SQLite on `/data` |
| Kubernetes (`k8s/`) | Deployment, Service, ConfigMap, Secret, PersistentVolumeClaim | SQLite volume or MongoDB |

## 7. Information View

| Entity | Key attributes | Relations |
|---|---|---|
| TenantEntry | plan, status, limits (instances, bindings, users) | owns all other entities (tenantId) |
| ServiceInstance | name, iaasProvider, resourceId, region, plan, status, suspended, privateEndpointId | 1 : n PrivateEndpoint, ServiceBinding |
| PrivateEndpoint | status, privateIpAddress, hostname, port, providerEndpointId, approvedAt | n : 1 ServiceInstance; 1 : n ServiceBinding |
| ServiceBinding | applicationId, status, hostname, privateIpAddress, port, revokedAt | n : 1 ServiceInstance, PrivateEndpoint |
| UserAccount / Role | roles, language, lock state / scopes | n : m |
| LogEntry | category, severity, event, subject, actor | |
| StoredFile | name, folder, contentType, size, sha256, labels, owner (createdBy) | content in the file content store under its id |

Endpoint states: `pendingAcceptance` → `approved` | `rejected` | `failed`; `approved` → `ready` | `disconnected` | `failed`; `ready` → `disconnected` | `failed`; `disconnected` → `ready` | `failed`; `rejected` and `failed` → `pendingAcceptance`.

## 8. Architecture Decisions

| # | Decision | Rationale |
|---|---|---|
| AD-1 | Hexagonal architecture, one EDM model for REST, OData and CLI | the same validation and authorization in every channel |
| AD-2 | The state of an instance is derived from its endpoints | one source of truth; no instance that claims to be ready without a ready endpoint |
| AD-3 | The approval is recorded, not performed | the provider APIs differ and need credentials of the customer; the workflow and the address are what consumers need |
| AD-4 | Only private address ranges | a private link that points to a public address would defeat its purpose |
| AD-5 | The address of an endpoint with active bindings is fixed | bindings hand the address out; changing it would silently break consumers |
| AD-6 | Multi tenancy through the tenant registry and the tenant of the token; XSUAA in `dedicated` mode | the same model as the other services of the platform; tenants never come from headers or parameters |
| AD-7 | Messages are stored as keys with arguments | notifications and errors read in English and German |
| AD-8 | Server-rendered web interface (Diet + tabler.io + htmx) next to the Fiori app | no build step and no client state; the same use cases and rights as REST; sidebars and language need no SPA |
| AD-9 | File metadata in the document store, bytes behind the `IFileContentStore` port | metadata gets the existing storages, queries and tenant purge; contents can move to object storage without touching the use case |
| AD-10 | Rights stay the four scopes; file rights map onto them (Read / Bind for own files / Manage) | one model for XSUAA role templates, tokens and the rights matrix |
