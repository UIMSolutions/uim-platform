# Messaging rules

## Publishing

1. The broker must be running or degraded. Publishing to a topic checks the topic's status, its schema, the size limits and, if a publisher is given, the topics that application may publish to. The daily quota of the tenant's plan counts publications, not copies.
2. Every active subscription of the broker whose filter and selector match gets a copy. A queue gets one copy, however many subscriptions lead to it.
3. Active bridges carry the message to their target broker, where step 2 repeats. Each broker is visited once per publication. `maxTtl` of a bridge limits the hops.
4. A queue refuses a copy if it is closed, full, or the message is too large. The copy is kept as `rejected` with the reason. A message without any receiver is kept as `rejected`, too.

Topic filters: `orders/*/created` matches one level at `*`, `ord*/eu` matches a prefix, `orders/>` matches one or more further levels.

Selectors: `priority`, `contentType`, `correlationId`, `deliveryMode`, `replyTo` and `topicString`, compared with `=` or `<>` and joined by `AND`.

Schemas: JSON payloads are checked for type, required members and member types on the top level only (JSON Schema and Avro records). Payloads for other formats are not checked.

## Consuming

`receive` hands out the next pending message: higher priority first, then the older one. The message is then `delivered` until the consumer settles it.

| Event | Result |
|---|---|
| acknowledge | `acknowledged` |
| reject, or no acknowledgement within `ackTimeoutSeconds` | back to `pending`, redelivery count + 1 |
| the same with `maxRedeliveryCount` used up (0 = no limit) | `deadLettered` |
| time to live over | `expired` |

The shortest time to live of message, subscription and queue applies. Dead and expired **persistent** messages are copied to the dead message queue of their queue, if it has one.

```mermaid
stateDiagram-v2
  [*] --> pending: published
  [*] --> rejected: refused or nobody interested
  pending --> delivered: receive
  delivered --> acknowledged: acknowledge
  delivered --> pending: reject or timeout
  delivered --> deadLettered: redeliveries used up
  pending --> expired: time to live over
  delivered --> expired: time to live over
```

## Housekeeping

The worker runs every `housekeepingIntervalSeconds` for all active tenants. It expires messages, takes back unacknowledged ones, and deletes finished messages after `messageRetentionDays` and audit entries after `logRetentionDays`. Timeouts therefore take effect at the next run, not to the second.
