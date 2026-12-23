# Connectivity rules

The rules the service enforces for service instances, private endpoints and bindings. They live in the domain (`domain/types/network.d`, `domain/enumerations/connectivity.d`, `domain/services/connectivity.d`) and in the use cases (`application/usecases/`). REST, OData and the CLI all go through the same use cases, so the rules and their messages (English and German) are the same in every channel.

## Values

| Value | Rule |
|---|---|
| Private IP address | IPv4 in 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16 or 100.64.0.0/10; IPv6 in fc00::/7. A public address is refused. |
| Host name | DNS labels of `a-z`, `0-9` and `-` (1–63 characters, not starting or ending with `-`), at least two labels, at most 253 characters |
| Port | 1–65535 (0: not set) |
| Region | 2–40 characters of `a-z`, `0-9` and `-` (`westeurope`, `eu-central-1`, `europe-west3`) |
| Resource ID, Azure | `/subscriptions/<id>/resourceGroups/<group>/providers/<namespace>/…` |
| Resource ID, AWS | `arn:aws:…` or an endpoint service `com.amazonaws.vpce.<region>.vpce-svc-…` |
| Resource ID, Google Cloud | `projects/<project>/regions/<region>/serviceAttachments/<name>` |

## Service instances

- Names are unique in a tenant. The plan of the tenant limits the number of instances.
- The provider and the resource ID cannot be changed after creation.
- Plan **standard** allows one private endpoint per instance, **premium** several. An instance with several endpoints cannot go back to standard.
- The state is derived from the endpoints and never set directly:

| Endpoints | State |
|---|---|
| the instance is suspended | suspended |
| none | pending |
| at least one ready | ready |
| at least one pending acceptance, approved or disconnected | provisioning |
| only rejected or failed ones | failed |

- **Suspend** (`SuspendInstance`, with a reason): no new endpoints, no new bindings, and `resolve` finds nothing. Existing bindings stay until they are revoked. **Resume** derives the state again.
- **Resolve** returns the endpoint that bindings use: the first ready endpoint with an address. Without one, the answer is 422 (CLI: exit code 1).
- **Delete** is refused while the instance has active bindings. Otherwise its endpoints and revoked bindings are deleted with it.

## Private endpoints

```
pendingAcceptance ──approve──▶ approved ──▶ ready ◀──▶ disconnected
        │                          │          │              │
        ├──reject──▶ rejected      └──────────┴──────────────┴──▶ failed
        └──────────────────────────────────────────────────────▶ failed
rejected, failed ──request again──▶ pendingAcceptance
```

- A new endpoint takes the provider and region of its instance and starts as `pendingAcceptance`. Its instance cannot be changed later.
- **Approve** (`ApproveEndpoint`) is only possible from `pendingAcceptance`. Afterwards the endpoint must have a private IP address, a host name and a port, either from the request or from the approval. `SetEndpointStatus` to `approved` takes the same path.
- **Reject** (`RejectEndpoint`) takes an optional message, which is shown as the state message.
- **SetEndpointStatus** follows the transitions above. Setting `ready` also needs the full address.
- While active bindings use an endpoint, its address, host name and port are fixed and the endpoint cannot be deleted.
- Every change of state recomputes the state of the instance.

## Bindings

- A binding needs a ready instance that is not suspended. It copies the host name, address and port of the resolved endpoint.
- An application has at most one active binding per instance (409 otherwise). The plan limits the number of **active** bindings.
- The instance and the application of a binding cannot be changed. Without a name, the binding is named after the application.
- **Credentials** (OData property `credentials`, JSON):

```json
{ "hostname": "orders-sql.privatelink.database.windows.net", "privateIpAddress": "10.20.4.12", "port": 1433,
  "serviceInstanceId": "orders-db", "privateEndpointId": "pe-orders-sql" }
```

- **Revoke** (`RevokeBinding`) sets `revoked` and the time. A revoked binding has no credentials. The housekeeping deletes revoked bindings after `bindingRetentionDays` (default 30).

## Notifications

| Kind | Priority | When |
|---|---|---|
| endpointBroken | high | an endpoint is disconnected, failed or rejected |
| endpointPending | medium | requests wait for approval |
| instanceSuspended | low | an instance is suspended |
| quota | medium | 80 % of the instance, binding or user quota (administrators) |
| change | low | changes of other users in the last 24 hours |
| suspendedTenant, lockedUser, failedLogins | | administrators only |

## Errors

Errors answer `{"error": {"code", "message", "requestId", "target"}}` in the language of `Accept-Language`.

| Status | Examples |
|---|---|
| 400 | invalid IP address, host name, port, region or resource ID; a public address |
| 403 | missing scope; a suspended tenant |
| 404 | unknown instance, endpoint or binding |
| 409 | a name exists; the application is already bound |
| 422 | a transition that is not allowed; quota; instance suspended or not ready; endpoint without address or still in use |
