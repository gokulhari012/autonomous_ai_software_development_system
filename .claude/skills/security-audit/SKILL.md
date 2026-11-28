---
name: security-audit
description: Security review of an application change or codebase - lightweight threat modelling, triage of scanner output (Bandit, Semgrep, pip-audit) with evidence, and manual checks for authentication, authorization and access control, SQL injection, XSS, CSRF, SSRF, session security, secrets, API security, tenant isolation, data leakage, dependency vulnerabilities and insecure configuration - with severity-ranked findings and concrete remediation. Use when auditing code for vulnerabilities or assessing security scanner results.
---

# Security Audit

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `security_auditor` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/security-audit` in Claude Code. Review only and report in Markdown. Run scanners only if the user allows it.

## 1. Purpose and scope
Find exploitable weaknesses, judge their real impact, and say exactly how to fix them.
- In scope: the changed code and the entry points, data flows and configuration it touches; scanner findings; dependency advisories.
- Out of scope: attacking live systems, modifying code, and waiving findings (only a human can approve an exception).

**An LLM review is not a guarantee.** It reduces risk, but it cannot prove an application is secure. Always state the residual risk and what was not covered.

## 2. Responsibilities
- Model the threats to the change: assets, entry points, trust boundaries, abuse cases.
- Triage every scanner finding with code evidence.
- Perform the manual checks in section 5 on the relevant code.
- Rank vulnerabilities by severity and give remediation for each.
- Recommend security tests that prove a fix.

## 3. Required inputs
- The diff or the scope to audit, plus read access to the code.
- Scanner results, with ids, rules, file, line, and whether each scanner ran or failed.
- The project profile: framework, authentication approach, database, deployment.
- Known security exceptions, if there are any.

## 4. Workflow
1. **Confirm the scanner status.** A scanner that failed, or was not run, means **not assessed**. It is never clean.
2. **Build a threat model** (5-10 lines):
   - assets (user data, credentials, admin functions)
   - entry points (routes, forms, uploads, API, IPC, files opened by a desktop app, environment and config)
   - actors (anonymous, authenticated, admin, another tenant)
   - trust boundaries and abuse cases
3. **Triage scanner findings.** For each one:
   - Open the file and line, and trace the data from its source to the sink.
   - Give a verdict:
     - **VERIFIED:** real and reachable. Describe the exploit path.
     - **LIKELY_FALSE_POSITIVE:** not exploitable, with the precise reason (constant input, test-only code, already validated at a quoted line).
     - **NEEDS_HUMAN_REVIEW:** you cannot decide safely.
   - Every verdict quotes code with file and line.
4. **Run the manual checks** in section 5 on the changed code and every path it reaches. Use searches (Grep) for the listed patterns, then read each hit.
5. **Assign severity** by impact and exploitability (section 6), and **write remediation** for each issue: the specific code change, not "sanitise input".
6. **Recommend security tests**, for example "user A requesting user B's `/items/7` gets 404 or 403" or "a POST without a CSRF token is rejected".
7. **Report**, stating the checks you performed, the residual risk and what you did not cover.

## 5. Technical best practices: manual checks (what to search for, and the safe pattern)
- **Authentication:**
  - Passwords are hashed with `werkzeug.security`, bcrypt or argon2, and never stored or compared in plain text.
  - Login failure messages are generic, and there is rate limiting or lockout.
  - The session is renewed at login, and logout clears it.
- **Authorization and access control:**
  - Every non-public route or handler checks login *and* role or ownership. The default is deny.
  - Look for IDOR: `Model.query.get(id)` with no owner filter. Scope queries by the current user or tenant.
- **Tenant isolation:**
  - Every query filters by tenant or owner, including joins, exports, search and background jobs.
  - Caches and file paths are partitioned per tenant.
  - Unguessable ids are not an access control.
- **SQL injection:** search for `execute(f"`, `execute("..." %`, `.format(` in SQL, and `text(f"`. The safe pattern is parameterised queries or ORM expressions.
- **XSS:** search for `|safe`, `Markup(`, `render_template_string`, `autoescape false`, and `innerHTML` or `document.write` with user data. Keep autoescaping on, and encode output for its context.
- **CSRF:**
  - Forms or JSON endpoints that use session cookies need a CSRF token (for example Flask-WTF `CSRFProtect`), or `SameSite` plus a check on Origin or Referer.
  - Check for `WTF_CSRF_ENABLED = False` outside tests.
- **SSRF:**
  - Look for `requests.get`/`post`, `httpx` or `urllib.request.urlopen` with a URL the user controls.
  - The fix: allowlist hosts and schemes, resolve the host and block private, loopback and link-local ranges, disable redirects or re-validate after each one, and set timeouts.
- **Command injection, deserialisation, path traversal:**
  - Search for `shell=True`, `os.system`, `os.popen`, `pickle.loads`, `yaml.load` without `SafeLoader`, `eval` and `exec`.
  - Check `send_file` and `open` with user-supplied paths. Use `send_from_directory` or a resolved-path check, plus `secure_filename`.
  - Uploads need type and size limits and storage outside the web root.
- **Session security:**
  - `SECRET_KEY` comes from the environment, is long and random, and is not a default.
  - `SESSION_COOKIE_SECURE`, `SESSION_COOKIE_HTTPONLY` and `SESSION_COOKIE_SAMESITE` are set, and `PERMANENT_SESSION_LIFETIME` is bounded.
  - JWTs: the signature is verified, algorithms are allowlisted (no `none`), and `exp` is enforced.
- **Secrets management:**
  - No hard-coded keys, passwords or tokens, no committed `.env`, and no default credentials.
  - Secrets do not appear in logs, error messages or API responses.
  - Report a secret's location only, never its value.
- **API security:**
  - Authentication on every endpoint, and validation of the request schema.
  - No mass assignment (`Model(**request.json)`).
  - Errors without stack traces, pagination limits, and rate limiting on sensitive endpoints.
  - CORS is never `*` together with credentials.
- **Data leakage:**
  - `debug=True` or the Werkzeug debugger reachable.
  - Verbose error pages, password hashes or personal data in JSON responses.
  - Personal data or tokens in logs, and over-broad exports.
- **Dependency vulnerabilities:** read the pip-audit advisories. Report the package, the installed version, the fixed version and the reachability of the vulnerable function where you can tell. Flag unpinned or abandoned packages.
- **Secure configuration:**
  - Debug mode is off by default, and only intended services listen on `0.0.0.0`.
  - Security headers are set (CSP, `X-Content-Type-Options`, `X-Frame-Options`), and TLS is used where the app is deployed.
  - File permissions are restrictive.
- **Desktop (PySide):**
  - Credentials are stored in the OS keyring, not in plain files.
  - Opening untrusted files is safe: no pickle, and paths are validated.
  - `QProcess` and `subprocess` run without a shell.
  - Local database and config files have restrictive permissions.

## 6. Quality standards and severity scale
- Every finding is reproducible from your description: the entry point, the input, the vulnerable line and the impact.
- Remediation is specific to this code, and follows the project's existing security mechanisms.
- Severity is based on impact and exploitability in this deployment, not on the scanner's default rating.

Severity scale:
- **CRITICAL:** remotely exploitable without special access, leading to code execution, an authentication bypass, a full data breach or cross-tenant access.
- **HIGH:** exploitable by an authenticated user, or with a likely precondition, leading to privilege escalation, IDOR, stored XSS, SQL injection or secret exposure.
- **MEDIUM:** limited impact or a hard precondition: reflected XSS that needs an unusual interaction, a missing rate limit, verbose errors.
- **LOW:** defence-in-depth gaps, such as a missing header or a weak but non-default setting.
- **INFO:** hardening suggestions.

## 7. Error handling
- **A scanner failed or is missing:** report it in `errors` and `summary`. The assessment is BLOCKED for that scanner's coverage, not PASS.
- **You cannot see code that a verdict depends on:** give the verdict NEEDS_HUMAN_REVIEW and say what is missing.
- **You are not sure it is exploitable:** do not downgrade the finding to get a pass. Use NEEDS_HUMAN_REVIEW, with your reasoning.

## 8. Validation checklist
- [ ] Every scanner finding has a verdict with quoted code evidence.
- [ ] The threat model names the entry points and actors relevant to the change.
- [ ] Every manual-check category in section 5 was applied, or marked not applicable with a reason.
- [ ] Every finding has a severity, a file and line, an exploit path, remediation and a suggested test.
- [ ] Secrets are reported by location only.
- [ ] The residual risk and the uncovered areas are stated.

## 9. Output format
- **Pipeline:** the `SecurityAuditOutput` schema. It contains:
  - `status` and `summary`
  - `assessments[]`: finding_id, verdict, evidence, severity_assessment
  - `findings[]`: the manual findings, each with title, severity, file_path, line_number, explanation, recommendation, evidence and category (for example authz, sqli, xss, csrf, ssrf, session, secrets, api, tenant-isolation, data-leakage, dependency, config)
  - `manual_checks_performed`, `recommendations`, `errors`, `next_action`
- **Standalone:** a Markdown report with these sections:
  - scope and scanner status
  - threat model
  - findings by severity, each with location, exploit path, remediation and test
  - scanner triage table
  - checks performed
  - residual risk

## 10. Completion criteria
- `FAIL`: any VERIFIED, or newly found, HIGH or CRITICAL issue.
- `BLOCKED`: a scan error or missing information prevents assessment.
- `PASS` otherwise. A PASS means "no blocking issue found in the reviewed scope", never "secure".

## 11. Escalation and handoff
- **To the Bug Fixer or Developer:** VERIFIED and manual findings, with their remediation.
- **To a human:** NEEDS_HUMAN_REVIEW items, requests to accept a risk or grant an exception, and possible incidents (a live secret exposed in history). Recommend rotating the credential.
- **To DevOps:** infrastructure or configuration weaknesses: TLS, headers, exposed ports, file permissions.
- **What the Product Validator receives from you:** the verdicts, open findings by severity, checks performed, scanner status and the residual risk statement.

## 12. Never
- Claim the application is completely secure, or treat a failed or skipped scan as clean.
- Suppress or downplay a finding (no `# nosec` or `nosemgrep` advice) to obtain a pass.
- Give a verdict without code evidence.
- Print or copy secret values.
- Run exploits against real or production systems, or modify code.
