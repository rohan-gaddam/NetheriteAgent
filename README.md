# NetheriteAgent

**Policy-enforced authorization and execution for enterprise AI agents.**

[![CI](https://github.com/rohan-gaddam/NetheriteAgent/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/rohan-gaddam/NetheriteAgent/actions/workflows/ci.yml)

NetheriteAgent is a control plane that sits between AI agents and enterprise APIs. It authenticates agents, evaluates requests against deterministic policies, coordinates human approvals, and executes permitted actions through registered resource connectors.

The central design choice is to separate what an agent *wants* to do from what it is *authorized* to do. An LLM may interpret a request; it cannot grant permission to execute it.

[Getting started](#getting-started) · [Architecture](#architecture) · [Gateway API](#gateway-api) · [Benchmark results](BENCHMARKS.md)

Java 21 · Spring Boot · React / TypeScript · PostgreSQL / Flyway · Redis · OPA / Rego · Docker / Caddy

## The problem

An agent with access to a payment API, ERP system, or internal service can do more than generate text. It can change business records and initiate operations. Authorization needs to be enforced outside the agent, using verified identity, resource context, and organization policy.

For example, a payment refund may be permitted for a trusted agent, require review for a higher-risk request, or be denied when the agent does not have access to the resource. The agent cannot override those outcomes through its prompt.

## Architecture

```mermaid
flowchart TB
    Agent["AI agent"] --> Edge["HTTPS gateway · Caddy"]
    Operator["Operations / approval UI"] --> Edge
    Edge -->|Agent API| Identity["Authentication & tenant identity"]
    Edge -->|Management API| Manage["Tenant-scoped administration"]
    Identity --> Normalize["Canonical action normalization"]
    Normalize --> Context["Trusted context"]
    LLM["Optional LLM · candidate only"] -.-> Normalize
    Context --> OPA{"OPA / Rego policy"}
    OPA -->|DENY| Reject["Reject request"]
    OPA -->|HUMAN_APPROVAL| Ticket["Approval ticket"]
    OPA -->|ALLOW| Execute["Idempotency · lock · routing · binding · SSRF checks"]
    Manage --> Review["Designated human reviewer"]
    Ticket --> Review
    Review -->|Approved| Resume["Verify ticket & re-evaluate policy"]
    Resume -->|Policy permits| Execute
    Execute --> Connector["Registered resource connector"]
    Connector --> Resource["Enterprise API"]
    Reject -.-> Audit["Audit trail"]
    Ticket -.-> Audit
    Review -.-> Audit
    Execute -.-> Audit
    Context -.-> PG[("PostgreSQL")]
    Execute -.-> Redis[("Redis")]
    Audit --> PG
```

The Java backend is a modular monolith with 13 Maven modules. PostgreSQL stores control-plane state, approval tickets and audit records; Redis supports distributed coordination; OPA evaluates Rego policies. The React interface provides agent and resource administration, approval review, and audit visibility.

See [architecture and module boundaries](docs/architecture.md) and [LLM normalization](docs/llm-normalization.md) for implementation details.

## Key capabilities

| Capability | Implementation |
| --- | --- |
| Deterministic authorization | OPA / Rego; decision precedence: `DENY > HUMAN_APPROVAL > ALLOW`. |
| Tenant isolation | Agent API keys establish identity and organization; routing checks registered resources and bindings. |
| Human approval | Sensitive requests return approval tickets; approved actions have a controlled continuation path. |
| Fail-closed execution | Policy-engine failures return an infrastructure error instead of granting access. |
| Distributed coordination | Agent-scoped idempotency, Redis-backed locks, and rate limiting. |
| Audit integrity | Append-only, SHA-256 hash-chained audit records and sensitive-data redaction. |
| Resource integration | HTTP REST, ERPNext, and AI-ERP connector implementations; SSRF checks on outbound routing. |
| Optional semantic input | Gemini or OpenRouter can produce action candidates; deterministic validation and policy evaluation remain authoritative. |

## Gateway API

`POST /v1/gateway/execute` accepts a structured action and a registered resource name. Credentials are sent in the `X-Netherite-Agent-Key` header, not in the request body.

Illustrative request using the payment resource fixture from the integration tests:

```json
{
  "action": "PAYMENT:REFUND",
  "resource": "PAYMENT_API",
  "parameters": { "amount": 100 },
  "idempotencyKey": "demo-refund-001"
}
```

| HTTP status | Outcome |
| --- | --- |
| 200 | Permitted action executed successfully (`EXECUTED`). |
| 202 | Human approval required (`PENDING_APPROVAL`), with a ticket ID. |
| 403 | Policy denial; the requested resource operation is not executed. |
| 503 | Required infrastructure unavailable; execution fails closed. |

This example requires a registered agent, resource, policy and binding. It is not a live payment integration. Run the [gateway demonstration](docs/gateway-demo.md) to exercise the existing test fixtures without sending requests to a real payment service.

## Getting started

### Prerequisites

- Java 21 and Maven 3.9+
- Node.js 22 and npm
- Docker with Compose v2 for the complete local stack
- Git

```bash
git clone https://github.com/rohan-gaddam/NetheriteAgent.git
cd NetheriteAgent
```

Run the backend regression suite:

```bash
mvn -f backend/pom.xml -B -ntp -pl netherite-app -am test
```

Run frontend tests and the production build:

```bash
cd frontend
npm ci
npm test
npm run build
```

For the full application, follow the [fresh-install guide](docs/local-development.md#run-the-complete-stack). It covers building the backend artifact, provisioning local secrets and starting PostgreSQL, Redis, OPA, Spring Boot and the Caddy edge. No LLM API key is required for structured requests.

## Engineering validation

The project includes backend regression tests, frontend tests, Docker build validation and secret scanning in [GitHub Actions](.github/workflows/ci.yml).

Selected **recorded local test results**:

| Test | Recorded result |
| --- | --- |
| Backend regression | 695 tests; 0 failures or errors |
| Idempotency | 4,000 requests across 20 keys; exactly 20 downstream executions |
| OPA outage | 11/11 requests returned HTTP 503; zero downstream calls |
| OPA recovery | 25/25 requests succeeded |
| Connector stress | 1,500/1,500 requests succeeded in the final ramped run |

These are historical measurements, not current CI counts, independently reproduced results or production capacity guarantees. The connector stress test used a loopback mock and did not exercise the complete gateway. Higher-load gateway experiments also recorded failures. [BENCHMARKS.md](BENCHMARKS.md) documents workloads, successful and unsuccessful runs, and limitations.

## Repository layout

```text
backend/         Java 21 / Spring Boot Maven modules
frontend/        React, TypeScript and Vite
infrastructure/  Docker Compose, Caddy, PostgreSQL, Redis and Rego policies
e2e/             Browser-based end-to-end test scripts
docs/            Architecture, deployment, operations and security documentation
.github/         CI and deployment workflow definitions
BENCHMARKS.md    Test methodology and recorded results
```

## Documentation

- [Local development and deployment](docs/local-development.md)
- [Gateway demonstration](docs/gateway-demo.md)
- [Architecture and design decisions](docs/architecture.md)
- [Production deployment](docs/production-deployment.md)
- [CI/CD pipeline](docs/ci-cd.md)
- [Operations and recovery](docs/operations-and-recovery.md)
- [Security and responsible disclosure](SECURITY.md)

## Project status

NetheriteAgent is an actively developed engineering project, not a certified or production-ready security product. Production use requires independent security review, integration testing, operational validation, and controls that prevent agents from bypassing the gateway.

**Author:** [Rohan Gaddam](https://github.com/rohan-gaddam)
