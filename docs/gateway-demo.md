# Gateway demonstration

This walkthrough uses the repository's existing automated test fixtures. It does not require an LLM API key, real payment credentials, or an enterprise service. The gateway integration test substitutes a mock HTTP connector with a deterministic response.

## 1. Run the focused suite

From the repository root, with Java 21 and Maven installed:

```bash
mvn -f backend/pom.xml -pl netherite-app -am -Dtest=GatewayIntegrationTest,OpaFailClosedSecurityTest,ConnectorExecutionFailClosedIdempotencyTest,ConnectorExecutionApprovedExecutionTest -Dsurefire.failIfNoSpecifiedTests=false test
```

The test profile and mocked dependencies provide an isolated exercise of gateway behavior; this is not an end-to-end deployment test against an actual OPA container or enterprise API.

| Test source | What to review |
| --- | --- |
| [GatewayIntegrationTest](../backend/netherite-app/src/test/java/io/netherite/gateway/GatewayIntegrationTest.java) | Authentication, tenant isolation, registered resources, successful mock execution, pending approval, idempotency and audit records. |
| [OpaFailClosedSecurityTest](../backend/netherite-app/src/test/java/io/netherite/securitysuite/OpaFailClosedSecurityTest.java) | Malformed, contradictory and unavailable policy responses. |
| [ConnectorExecutionFailClosedIdempotencyTest](../backend/netherite-app/src/test/java/io/netherite/connectors/service/ConnectorExecutionFailClosedIdempotencyTest.java) | Fail-closed execution, retry handling and agent-scoped idempotency. |
| [ConnectorExecutionApprovedExecutionTest](../backend/netherite-app/src/test/java/io/netherite/connectors/service/ConnectorExecutionApprovedExecutionTest.java) | Continuation of approved actions and protection against bypass. |

## 2. Inspect the request contract

The fixture registers a tenant, agent, resource named `PAYMENT_API` and action binding. A structured request to `POST /v1/gateway/execute` has this shape:

```json
{
  "action": "PAYMENT:REFUND",
  "resource": "PAYMENT_API",
  "parameters": {
    "amount": 100
  },
  "idempotencyKey": "demo-refund-001"
}
```

The agent identity is derived from the `X-Netherite-Agent-Key` header. Resource names resolve to the configured catalog, not a caller-supplied URL.

Inspect these assertions in `GatewayIntegrationTest`:

- `testValidApiKeyReachesPipeline`: a valid agent key reaches the execution pipeline and returns 200 from the mocked connector flow.
- `testInvalidApiKeyRejected`: an invalid key returns 401.
- `testHumanApprovalReturnsTicket`: the fixture changes the agent to `TIER_3` and returns 202 with `PENDING_APPROVAL` and a ticket ID.
- `testGatewayRequestAudited`: the request generates an audit record.

The actual policy decision depends on the prepared context and configured policy. Do not assume that a certain payment amount or action type always produces a specific decision.

## 3. Examine the enforcement path

Start at [AgentGatewayController](../backend/netherite-app/src/main/java/io/netherite/api/AgentGatewayController.java), then follow [ConnectorExecutionService](../backend/netherite-app/src/main/java/io/netherite/connectors/service/ConnectorExecutionService.java) and the [base Rego policy](../infrastructure/docker/opa/policies/base.rego).

The enforcement pipeline separates policy outcomes from infrastructure failures, checks authorization and resource bindings before outbound execution, and records audit events. Human approval is a separate workflow, not a permission granted by the LLM.

For a visual walkthrough of the running administration and approval interface, start the separate local stack described in [local development](local-development.md). Use only synthetic data and mock resources in demonstrations.
