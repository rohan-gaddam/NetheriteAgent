# Local development

This guide uses a fresh checkout and standard toolchain installations. For a production environment, use the [deployment and hardening guide](production-deployment.md).

## Prerequisites

| Tool | Version / notes |
| --- | --- |
| Java | JDK 21 |
| Maven | 3.9+; CI uses Maven with Java 21 |
| Node.js | 22 LTS, matching CI |
| Docker | Docker Engine or Docker Desktop with Compose v2 |
| Git | For cloning the repository |

The Linux/macOS secret generator also uses Bash, `xxd`, `unzip`, and standard shell utilities. On Windows, use PowerShell and the Windows secret generator. Confirm that `java -version`, `mvn -version`, `node --version`, and `docker compose version` report working installations.

## Run tests and builds

From the repository root:

```bash
mvn -f backend/pom.xml -B -ntp -pl netherite-app -am test
```

In a separate terminal, from the repository root:

```bash
cd frontend
npm ci
npm test
npm run build
```

The backend suite uses the project's test configuration. External-infrastructure integration tests have additional requirements; see [CI/CD](ci-cd.md). The [gateway demo](gateway-demo.md) describes a focused test run that uses a mock downstream.

On Windows, `./build_backend.ps1` also runs Maven against the backend, using the installed toolchain or an existing optional `.tools` installation.

## Run the complete stack

Use a disposable local development environment, not a shared or production deployment. The Compose stack publishes HTTP and HTTPS ports on the host; keep it isolated from untrusted networks. The database, Redis and OPA services are on the Docker network, not published as host ports.

### 1. Build the backend artifact

From the repository root:

```bash
mvn -f backend/pom.xml -pl netherite-app -am -DskipTests package
```

The host-side secret generation scripts extract the application's BCrypt dependencies from `backend/netherite-app/target/netherite-app-0.1.0-SNAPSHOT.jar`, so this step must precede secret generation.

### 2. Configure and generate local secrets

Linux/macOS, from the repository root:

```bash
cd infrastructure/docker
cp .env.example .env
# Edit .env: set OWNER_EMAIL to a local login identity; retain SITE_ADDRESS=localhost.
read -r -s -p 'Owner login password: ' OWNER_PASSWORD
printf '\n'
export OWNER_PASSWORD
bash scripts/generate-secrets.sh
unset OWNER_PASSWORD
```

Windows PowerShell, from the repository root:

```powershell
Set-Location infrastructure/docker
Copy-Item .env.example .env
# Edit .env: set OWNER_EMAIL to a local login identity; retain SITE_ADDRESS=localhost.
& ./scripts/generate-secrets.ps1
```

The PowerShell script prompts for the owner password if `OWNER_PASSWORD` is not set. The scripts create the Docker secret files under the git-ignored `secrets/` directory. Do not copy secrets into `.env`, commit them, or run the generators against an existing deployment: rerunning them can rotate credentials. Preserve the credential-encryption key for an existing database.

The default LLM provider is `none`. Structured action requests do not require an LLM key. Natural-language normalization needs a configured provider and its corresponding file secret; see [LLM normalization](llm-normalization.md).

### 3. Build and start the stack

From `infrastructure/docker`:

```bash
docker compose config --quiet
docker compose up -d --build
docker compose ps -a
```

Compose starts PostgreSQL, Redis and OPA, runs a migration service, then starts the backend and frontend. The runtime app does not run Flyway migrations itself.

Inspect status and logs if startup fails:

```bash
docker compose logs migrate app frontend
```

The default application address is **https://localhost**. If the HTTPS port is already occupied, adjust `HTTPS_PORT` in `.env` and use the corresponding port in your URL.

### 4. Verify the local application

Caddy uses an internal CA for localhost. Trust the CA only for your isolated development environment if required by your browser; the CA is ephemeral with the current container configuration. Do not disable certificate verification for application requests containing credentials. See the [TLS configuration](production-deployment.md#14-tls--https-caddy) for deployment details.

For a local-only, credential-free health probe against the default port:

```bash
curl -kfsS https://localhost/healthz
curl -kfsS https://localhost/actuator/health/readiness
```

Open the UI and sign in using the `OWNER_EMAIL` configured in `.env` and the owner password provided during secret generation. The owner organization is bootstrapped with its designated authorized person on first owner login.

Use test organizations, mock resources, and synthetic data. Do not connect the local evaluation instance to a production enterprise API.

### 5. Stop the stack

```bash
docker compose down
```

This stops the local containers without explicitly removing their named database and Redis volumes. Do not add `-v` unless you intend to delete the local persisted state.

## Frontend development

With the Compose stack running on its default HTTPS port, use a separate terminal:

```bash
cd frontend
npm ci
npm run dev
```

Vite starts on `http://localhost:3000`. Its development proxy forwards `/v1` and `/actuator` to `https://localhost` and handles the local TLS and cookie differences for HTTP development. This proxy is for local development only.

## Further reference

- [Gateway demonstration](gateway-demo.md) — focused automated test walkthrough.
- [Architecture](architecture.md) — modules, tenant authorization and approval rules.
- [Deployment](production-deployment.md) — secrets, TLS, migration and health checks.
- [Operations and recovery](operations-and-recovery.md) — backups, disposable restore drills and operational checks.
- [CI/CD](ci-cd.md) — CI gates and additional integration-test requirements.
