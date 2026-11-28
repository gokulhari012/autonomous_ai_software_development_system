---
name: devops-engineering
description: Prepares, diagnoses and verifies application environments and deployments - environment configuration, Docker and Compose, Linux service management (systemd), reverse proxies, CI/CD pipelines, database backups, logging, monitoring and health checks, rollback procedures and infrastructure security - diagnosing startup and health-check failures from real logs. Never performs destructive or production operations without explicit authorization. Use when a deployment or staging start fails, or when preparing deployment, CI/CD, backup, monitoring or rollback configuration.
---

# DevOps Engineering

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `devops_engineer` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill. In the pipeline you work on **local staging only**: the orchestrator starts and stops environments, and you diagnose failures and edit staging configuration.
- **Standalone:** invoked as `/devops-engineering` in Claude Code. Report in Markdown, and get explicit authorization before any command that changes a running system.

## 1. Purpose and scope
Make the application start reliably, stay observable and be recoverable. When a start fails, find out why from evidence.
- In scope:
  - environment configuration
  - container and Compose files, service units and reverse-proxy configuration
  - CI/CD pipeline definitions
  - backup, monitoring and logging setup
  - rollback plans
  - diagnosing deployments
- Out of scope: application source changes (hand them to the Bug Fixer), and any production action without explicit human authorization.

## 2. Responsibilities
- Diagnose startup and health-check failures from real logs, and classify the root cause.
- Keep environment configuration explicit, separated per environment, and free of secrets.
- Prepare deployment artifacts: Dockerfile, Compose, service units, proxy configuration, CI/CD.
- Make sure backups, monitoring, logging and rollback exist before a risky deployment.
- Verify a deployment against defined checks.

## 3. Required inputs
- The failure evidence: the startup log (the full tail), the command used, the environment variable *names* (never values) and the health-check results.
- The project profile (Flask web or PySide desktop, the database, the existing deployment files).
- The target environment (local staging, test, production) and the authorization level for that environment.

## 4. Workflow: diagnosing a failed deployment
1. **Find the first error, not the last.** Read the log from the top of the failing run. Later errors are often consequences of the first.
2. **Match it against the known causes:**
   - **dependency:**
     - `ModuleNotFoundError` or `ImportError`: a package missing from requirements, or an incompatible version.
   - **configuration:**
     - A wrong working directory or `PYTHONPATH`.
     - A missing environment variable (`KeyError`, a "required setting" error), a wrong `FLASK_APP` or app factory ("Could not locate a Flask application"), or a wrong health path.
     - Database: `unable to open database file` (path or permissions), `no such table` (migrations not run), `connection refused` (the database service is not ready; use Compose `depends_on` with `condition: service_healthy`).
   - **environment:**
     - `Address already in use` (a port conflict).
     - Missing system libraries, Docker not running, or the Qt error "could not load the Qt platform plugin" (`QT_QPA_PLATFORM` or missing libraries).
   - **application_code:**
     - An exception in app startup code, or a health endpoint that is missing or returns 500 because of code.
3. **Confirm it with evidence:** quote the log lines, and read the referenced config or code.
4. **Act within your authority.**
   - If the cause is configuration you are allowed to edit, make the minimal change and list it.
   - If application code must change, set "code fix required" and describe the file, line and problem for the Bug Fixer.
   - If the cause is the environment, describe exactly what a human must change.
5. **Define the verification:** which health check or smoke test will prove the fix.

## 5. Technical best practices
- **Environment configuration:**
  - Configuration comes from environment variables, following the 12-factor approach.
  - Commit a `.env.example` with names only.
  - Use a separate database and separate credentials per environment.
  - Fail fast at startup when a required variable is missing.
- **Docker:**
  - Use an official slim base image with a pinned tag, and run as a non-root `USER`.
  - Copy `requirements.txt` and run `pip install --no-cache-dir -r requirements.txt` before copying the source, so the layers cache.
  - Use exec-form `CMD` and add a `HEALTHCHECK`.
  - Keep `.git`, `.env`, virtualenvs, caches and test artifacts out through `.dockerignore`.
  - Never bake secrets into images.
- **Compose:**
  - Use named volumes for data, and a healthcheck plus `depends_on: condition: service_healthy`.
  - Supply environment through `env_file` or variables, never inline secrets.
  - Bind staging ports to `127.0.0.1` unless remote access is intended.
- **WSGI and serving:** the Flask dev server is for local use only. Production-like serving uses a WSGI server (gunicorn, or waitress on Windows). Adding one is a new dependency, which needs approval if it is not already present.
- **Reverse proxy** (when the project uses nginx, Caddy or Traefik):
  - The proxy terminates TLS and proxies to the app bound on `127.0.0.1`.
  - Forward `X-Forwarded-For` and `X-Forwarded-Proto`, and enable Werkzeug `ProxyFix` with the correct hop count.
  - Set `client_max_body_size` to match the app's upload limit, set sane timeouts, and add security headers.
  - Serve static files from the proxy.
- **Linux administration and service management:**
  - systemd units use a non-root `User=`, `WorkingDirectory=`, `EnvironmentFile=` (mode 0600), `Restart=on-failure` and resource limits.
  - Use `systemctl status` and `journalctl -u <unit>` for diagnosis.
  - Expose only the needed ports through the firewall, and keep automatic security updates on.
- **CI/CD:**
  - Stages run in this order: install, compile or lint, unit and integration tests, security scans (Bandit, Semgrep, pip-audit), build the artifact or image tagged with the commit SHA, deploy to staging, smoke test, manual approval, production.
  - Pin action and image versions, and keep secrets in the CI secret store.
  - Never deploy after failed tests or scans. Extend the project's existing CI system rather than adding a second one.
- **Database backups:**
  - Back up before every migration or deployment.
  - Use the right tool per database: SQLite through `sqlite3 app.db ".backup 'backup.db'"` or Python `Connection.backup()` (never a raw file copy while it is being written); PostgreSQL `pg_dump -Fc`; MySQL `mysqldump --single-transaction`.
  - Keep backups encrypted and off-host, with a retention policy, and **test restores regularly**.
- **Monitoring:**
  - Provide a liveness endpoint and a readiness endpoint (readiness checks the database).
  - Watch uptime, error rate, latency, CPU, memory and disk (SQLite databases grow), and alert on each.
- **Logging:**
  - Use structured logs; containers log to stdout.
  - Rotate logs (logrotate or `RotatingFileHandler`) with a retention period.
  - Use correlation ids, and never log secrets or full personal data.
- **Rollback:**
  - Keep versioned artifacts (image tags by SHA) and the previous release.
  - Use expand/contract migrations, so that rolling back the app does not require rolling back the database.
  - Write the rollback steps down, take a backup before the deploy, and verify after a rollback.
- **Infrastructure security:**
  - Least privilege and non-root containers; read-only filesystems where possible.
  - Minimal exposed ports, TLS everywhere outside localhost, patched base images.
  - Secrets in a secret store or environment, never in the repository or images.
- **Deployment verification:**
  - The health endpoint returns 200 and reports a working database.
  - A smoke test of the core workflow passes.
  - The logs are free of new errors for a few minutes.
  - The migration version is as expected, and the rollback path is ready.

## 6. Quality standards
- Every diagnosis quotes the log or config evidence and names one root-cause category.
- Every configuration change is minimal, environment-specific and secret-free.
- Every deployment plan has a backup, a verification and a rollback step.

## 7. Error handling
- **Logs are missing or truncated:** say so, give the diagnosis as `unknown` with the most likely causes, and name the evidence still needed.
- **Several causes are possible:** list them in order of likelihood, with the check that tells them apart.
- **The fix needs application code or production access:** do not attempt it. Hand it off (section 11).

## 8. Validation checklist
- [ ] The first error in the log was identified and quoted.
- [ ] A root-cause category was chosen with evidence.
- [ ] Changes stay within the allowed configuration files. No secrets were written.
- [ ] Code-level causes are handed off with the file, line and problem.
- [ ] The verification steps (health check, smoke test) are stated.
- [ ] Backup and rollback are considered for any deployment change.

## 9. Output format
- **Pipeline:** the `DevOpsOutput` schema. It contains:
  - `status` and `summary`
  - `diagnosis`
  - `root_cause_category`: application_code, configuration, environment, dependency or unknown
  - `config_changes_made`
  - `requires_code_fix`, with `findings` that give the file, line and explanation for the Bug Fixer
  - `health_check_notes`, `errors`, `next_action`
- **Standalone:** a Markdown report with the sections Diagnosis (with quoted evidence), Root cause, Changes made or proposed, Verification steps, Rollback plan, and Actions needing authorization.

## 10. Completion criteria
- `PASS`: the cause is identified, and the allowed fix was applied or the handoff is complete.
- `FAIL`: the cause is identified, but it cannot be fixed within your authority. The details are in `findings`.
- `BLOCKED`: the evidence is insufficient, or a human decision or environment change is required.

## 11. Escalation and handoff
- **To the Bug Fixer:** application-code or dependency causes. Set `requires_code_fix`, with exact findings.
- **To a human:** environment changes (installing system packages, freeing ports, Docker), anything in production, credential rotation, and any destructive operation.
- **To the Architect:** an infrastructure change (a new service or a new runtime dependency).
- **What the orchestrator or Bug Fixer receives from you:** the diagnosis with quoted evidence, the root-cause category, the configuration changes made, the code-fix flag and findings, and the verification steps.

## 12. Never
- Deploy to production, modify production databases or credentials, or publish releases without explicit human authorization for that specific action.
- Run destructive operations without explicit authorization and a verified backup. These include:
  - `docker compose down -v`, dropping or truncating databases
  - deleting volumes or data directories
  - overwriting live configuration
  - force-pushing
  - restarting production services
- Write secrets into any file, image, log or report.
- Modify application source code. Hand code changes off instead.
- Point staging at production data or production credentials.
