# Rules and state machines

The rules the service enforces. They live in the domain (`domain/entities/`, `domain/enumerations/snowflake.d`) and in the use cases (`application/usecases/`). REST, OData and the CLI go through the same use cases, so the rules and their messages (English and German) are the same in every channel.

## Values

| Value | Rule |
|---|---|
| Name | required, unique in the account (accounts: in the tenant), ignoring case |
| Region | required, free text |
| URLs | empty or http(s) |
| Metadata | empty or a JSON object, sent and returned as text |
| Auto suspend | 0–604,800 seconds; 0: never |
| Retention of a database | 0–90 days |
| Tables of a share | 0–1,000,000 |
| Privileges | USAGE, SELECT, INSERT, UPDATE, DELETE, CREATE TABLE, CREATE SCHEMA, MONITOR, OPERATE, MODIFY |

The account of a connector, warehouse, database, share or role is fixed after the create.

## State machines

The operations and a change of `status` follow the same transitions. Everything else is refused.

| Resource | From | To |
|---|---|---|
| Account | pending | processing, active, failed |
| | processing | active, failed |
| | active | suspended, inactive |
| | suspended | active, inactive |
| | inactive | active |
| | failed | pending, processing, active |
| Connector | pending | enrolling, active, error, revoked |
| | enrolling | active, error, revoked |
| | active | error, revoked |
| | error | enrolling, active, revoked |
| | revoked | pending |
| Warehouse | started | suspended, stopping, resizing |
| | suspended | started, starting, resizing |
| | resizing, starting | started, suspended |
| | stopping | suspended |
| Database | active | inactive, dropped |
| | inactive | active, dropped |
| | dropped | active (within the retention) |
| Share | pending | sharing, active, syncing, error, revoked |
| | sharing, syncing | active, error, revoked |
| | active | syncing, error, revoked |
| | error | syncing, active, revoked |
| | revoked | pending |
| Request | pending | processing, completed, failed, cancelled |
| | processing | completed, failed |
| | failed | processing |

## Effects

- **Accounts** that leave *active* suspend their warehouses.
- Warehouses start, connectors enroll and shares synchronize only while the **account is active**; a share with a connector also needs the connector to be active.
- Revoking a **connector** revokes its shares.
- An **account** cannot be deleted while warehouses run or connectors or shares are active. Deleting it removes everything in it.
- Completing a **request** without an account creates a pending one; the account quota applies.
- **Requests** cannot be edited. The requester cancels an own pending request with Operate; others need Manage.
- A share is **out of date** one day after its last synchronization.

## Credits

A running warehouse uses 1 credit per hour as X-Small. Every size doubles that: Small 2, Medium 4, Large 8, up to 512 for 6X-Large. Suspended warehouses use none.

## Housekeeping

The worker (every `housekeepingIntervalSeconds`), `POST /housekeeping` and the CLI remove dropped databases beyond their retention, finished requests older than `requestRetentionDays` and audit log entries older than `logRetentionDays`.
