# Agentry approuter

Single entry point on SAP BTP / Cloud Foundry: XSUAA login, CSRF protection and routing.

| Route | Target | Scope |
|---|---|---|
| `/odata/v4/agentry/*` | `agentry-srv` destination (backend OData v4) | GET: every role; writes: `AgentryOperator`, `AgentryAdmin` (the backend checks the exact scope) |
| `/api/v1/*`, `/rest/v1/*` | `agentry-srv` destination (backend REST) | as above; reading notifications: every role |
| `/auth/*` | `agentry-srv` destination (current user) | every role |
| `/ui/*` | `agentry-srv` destination (web console; it checks its own CSRF token) | every role |
| `/*` | `resources/` (copy of `../frontend`) | every role |

The tenant is resolved from the host name (`TENANT_HOST_PATTERN`). `/callback/*` is not routed: the SaaS registry calls the backend directly with its own token.

## Local run

1. `cf create-service-key agentry-xsuaa local && cf service-key agentry-xsuaa local`
2. Paste the credentials into `default-env.json` (git-ignored, never deployed).
3. Start the backend (`cd ../backend && dub run`) on port 8117.
4. `npm install && npm run start:local` → http://localhost:5000
