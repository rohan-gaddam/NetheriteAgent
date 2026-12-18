# Security policy

NetheriteAgent is an independent, actively developed engineering project. No release is currently designated as a supported production security product, and the repository's test results do not establish certification or production readiness.

## Reporting a vulnerability

If you discover a vulnerability, please do not publish credentials, private exploitation details, or sensitive data in public issues or pull requests.

Use GitHub's private vulnerability reporting feature from the repository's Security tab if it is enabled. Otherwise, contact the [maintainer](https://github.com/rohan-gaddam) to arrange a private reporting channel before sharing details.

Useful information includes:

- Affected commit or version, component and configuration.
- A concise description, expected and observed behavior, and security impact.
- Minimal reproduction using a disposable environment and synthetic data.
- Relevant redacted logs or traces.

Do not test against systems that you do not own or have authorization to test. If a real credential was exposed, rotate or revoke it through its issuing service; deleting a file alone does not remove it from Git history.

## Deployment considerations

Before evaluating the full application, generate fresh local secrets, isolate the demo environment, and avoid production resources or personal data. Review the [deployment guide](docs/production-deployment.md), [architecture](docs/architecture.md) and [documented benchmark limitations](BENCHMARKS.md).

The gateway can govern only requests that are routed through it. A production integration must prevent direct agent access that bypasses authorization enforcement, and independently validate policies, recovery, network restrictions, dependency security and audit retention.
