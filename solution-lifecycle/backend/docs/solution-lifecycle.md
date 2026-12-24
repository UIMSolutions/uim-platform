# Lifecycle rules

## Deployment descriptor

The descriptor of an archive is the mtad as **JSON** (`ID`, `version`, `description`, `modules`, `resources`). YAML is not parsed.

```json
{
  "_schema-version": "3.3", "ID": "com.example.shop", "version": "1.2.0",
  "modules": [
    { "name": "shop-srv", "type": "nodejs", "provides": [{ "name": "shop-api" }], "requires": [{ "name": "shop-db" }] },
    { "name": "shop-ui", "type": "approuter.nodejs", "requires": [{ "name": "shop-api" }] }
  ],
  "resources": [{ "name": "shop-db", "type": "com.sap.xs.hdi-container" }]
}
```

- Module names are unique; every required name is a resource or provided by a module.
- Id and version given next to the descriptor must match it.
- One archive per MTA id, namespace and version.

## Effect of operations

The target changes only when its operation ends.

| Operation | finished | failed | aborted |
|---|---|---|---|
| deploy | `deployed` with modules and version | `failed`; deploy again to repeat | `failed` (nothing ran before) |
| update | `deployed` in the new version | previous version stays, `failed` | previous state |
| undeploy | the solution is removed | `failed` | previous state |
| subscribe | `subscribed` | `failed`; subscribe again to repeat | `failed` (not subscribed before) |
| unsubscribe | the subscription is removed | `failed` | previous state |

- One active operation per solution or subscription.
- Undeploying is refused while other tenants subscribe.
- An operation fails if its archive or provider disappears while it runs.
- The worker advances operations every `operationIntervalSeconds`; `POST /operations/{id}/poll` advances one step at once.

## Deployment gateway

`IDeploymentGateway` (`ports/gateways/deployments.d`) is the port to the platform:

| Method | Task |
|---|---|
| `step(operation, modules)` | do the next step; return progress, message, `finished` or `error` |
| `deployedModules(operation, modules)` | the modules as they run, with state and URLs |
| `cancel(operation)` | stop an aborted operation |

`SimulatedDeploymentGateway` finishes a quarter per step and calls no platform. The extension descriptor `{"simulateFailure": true}` makes an operation fail. A real implementation belongs in `infrastructure/clients/` and is passed to the use case in `infrastructure/container.d`.
