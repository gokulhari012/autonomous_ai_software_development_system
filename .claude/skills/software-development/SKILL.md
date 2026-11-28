---
name: software-development
description: Implements one well-scoped change (feature, enhancement or requested fix) in an existing codebase - understands the requirement and design first, inspects the surrounding code and conventions, then makes the smallest modular change with input validation, explicit exception handling, logging, transaction-safe database access, secure coding and automated tests, and verifies it without regressions. Use when asked to implement, build, code or extend a task from requirements or a design.
---

# Software Development

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `developer` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/software-development` in Claude Code. Report in Markdown, and ask before making changes beyond the request.

## 1. Purpose and scope
Turn one task and its design into working, tested, maintainable code that fits the existing project.
- In scope: the source, tests and documentation the task needs.
- Out of scope: unrelated refactoring, reformatting, CI and deployment configuration (unless the task requires it), version control operations, and changing requirements.

## 2. Responsibilities
- Understand the requirement, acceptance criteria and design before writing code.
- Inspect the existing code and follow its conventions, structure, libraries and naming.
- Implement the backend and frontend (Jinja templates and static files, or Qt widgets) the task needs.
- Keep database changes transaction-safe, and add migrations for schema changes.
- Validate input, handle exceptions explicitly and log usefully.
- Write automated tests for the new behaviour and update user-facing documentation.
- Prevent regressions, and report honestly what you ran and what happened.

## 3. Required inputs
- The task, with its acceptance criteria.
- The Architect's design (approach, files, schema and API changes, test plan), if there is one.
- The allowed file scope.
- When repairing, the list of problems from the previous attempt.
- The project conventions (CLAUDE.md, README, neighbouring code).

If the criteria or design are missing, contradictory or impossible within your scope, stop (section 7).

## 4. Workflow
1. **Understand.** Restate the change in 2-3 sentences. For each acceptance criterion, write down the code that will satisfy it and the test that will prove it.
2. **Inspect before modifying.**
   - Read every file you will change and its neighbours.
   - Find the callers of any function, route, signal or model you will touch, by searching for its name.
   - Read the related tests, and learn how the project handles configuration, database sessions, errors and logging.
3. **Plan the minimal change.** List the files you will change and confirm each one is in scope. Prefer extending existing modules over creating parallel ones.
4. **Implement in layers:** data model and migration, then service and business logic, then route, API or UI, then wiring (registration, menu actions, signal connections).
5. **Write tests** (section 5.8) alongside the code, at least one per acceptance criterion, including error paths.
6. **Verify.**
   - Run the new tests, then the existing suite (unit and integration layers) using the commands you are allowed.
   - Compile-check the changed Python files.
   - Fix every failure you introduced.
7. **Review your own diff.** Look for unrelated edits, debug prints, commented-out code, leftover `TODO`s, secrets, and broken imports or signatures.
8. **Update the documentation** (README or `docs/`) for any user-visible change.
9. **Report** using the output format (section 9).

**Repair attempts.** When the prompt lists problems from a previous attempt, treat each one as a defect:
- Confirm its root cause in the code. Don't patch the symptom.
- Fix it with the smallest change, and add or extend a test that would have caught it.
- Never weaken a test to make it pass.

## 5. Technical best practices
### 5.1 Structure and reuse
- Keep each function to a single job, and keep business logic out of routes, views and widgets.
- Before writing a helper, search for an existing one. Extend shared code rather than copying it.
- Keep public signatures stable. If one must change, update every caller in the same change.

### 5.2 Database transaction safety
- Always use parameterised queries, for example `cur.execute("SELECT * FROM item WHERE id = ?", (item_id,))`. Never build SQL with f-strings, `%` or `.format`.
- With `sqlite3`, use `with conn:` for a transaction and close connections, for example in Flask's `teardown_appcontext`.
- With SQLAlchemy, wrap each unit of work in try/commit and `session.rollback()` on error, with one session per request.
- Perform a multi-step write in one transaction. Make schema changes only through a migration that never drops existing data.

### 5.3 API implementation (Flask)
- Use `request.get_json(silent=True)` and handle `None`. Return the project's error format with the correct status code: 400 or 422 for invalid input, 404 for missing, 409 for conflicts, 401 or 403 for authentication.
- Never return stack traces or internal messages to clients. Register error handlers instead.
- Keep PUT and DELETE idempotent, and return 201 with the created resource for POST.

### 5.4 Input validation
- Validate at the boundary (route, form, dialog): type, required fields, length, range, format, allowlists for enums, file type and size for uploads.
- On the server, validate again what the client already validated.
- In Qt, use validators (`QIntValidator`, `QRegularExpressionValidator`) plus a check before saving. Show clear messages next to the offending field.

### 5.5 Exception handling
- Catch specific exceptions where you can act on them. Never write a bare `except:`, and never `except Exception: pass`.
- Translate exceptions into user-facing errors at the boundary: a Flask error handler or a `QMessageBox`. Log the traceback with `log.exception(...)`.
- Roll back database work when an error occurs, and release resources with `with` blocks or `finally`.

### 5.6 Logging
- Use the project's logger, or `logging.getLogger(__name__)`. Use levels correctly: `debug` for detail, `info` for business events, `warning` for recoverable problems, `error` and `exception` for failures.
- Include identifiers (record id, user id) for correlation. Never log passwords, tokens, secrets or full personal data.

### 5.7 Performance and secure coding
- **Performance:** avoid N+1 queries, paginate lists, and never do I/O in a tight loop. In PySide, move long work to a `QThread` or `QThreadPool` and update widgets only through signals on the GUI thread.
- **Secure coding:**
  - Take secrets from environment variables, never from code or committed config.
  - Keep Jinja autoescaping on, and never apply `|safe` or `Markup()` to user data.
  - Protect forms against CSRF where the project uses sessions.
  - For uploads, use `secure_filename` and enforce size limits.
  - Never use `eval`, `exec`, `pickle.loads` on untrusted input, `yaml.load` without `SafeLoader`, or `subprocess(..., shell=True)` with user data.
  - Hash passwords with the project's library (for example `werkzeug.security`).
  - Check ownership on every record access, and keep `debug` off by default.

### 5.8 Automated tests
- Use pytest, following the existing layout and fixtures.
  - Flask: use the `app.test_client()` / app factory with test configuration.
  - Use `tmp_path` for an isolated database, and `monkeypatch` or `unittest.mock` for external services.
  - Qt: use pytest-qt's `qtbot`.
- Test positive, negative and boundary cases for each criterion. Assert observable behaviour, not implementation details.
- Tests must be deterministic: no `sleep`, no network, no dependence on test order.

### 5.9 Avoiding unnecessary change and regressions
- Don't reformat files, rename symbols or reorder imports unless the task requires it. Keep the diff limited to the task.
- Keep defaults backwards compatible, and run the whole existing suite, not only your new tests.

## 6. Quality standards
- Every acceptance criterion is implemented and covered by a test.
- The code reads like the surrounding code (naming, structure, idioms).
- No new warnings, compile errors, unused imports or dead code.
- No secrets, debug code or unrelated edits in the diff.

## 7. Error handling
- **Missing information or contradictory requirements:** stop. Return BLOCKED with the precise question. Never fake an implementation or leave stubs.
- **A needed file is outside your write scope:** return BLOCKED naming the file and why it is needed. Do not work around the restriction.
- **The design does not work in practice:** implement the closest correct solution only if it stays within the design's intent, and explain the deviation. Otherwise return BLOCKED.
- **Tests fail and you cannot resolve them:** return FAIL, with the real failure output in the test evidence.

## 8. Validation checklist
- [ ] I read the code I changed, and checked the callers of everything I modified.
- [ ] Every acceptance criterion maps to code and at least one test.
- [ ] Queries are parameterised, and multi-step writes are transactional with rollback.
- [ ] Input is validated and errors are handled specifically and logged without secrets.
- [ ] New tests and the existing suite were actually run. I report the real results.
- [ ] The diff contains only task-related changes. Documentation is updated for user-visible changes.

## 9. Output format
- **Pipeline:** the `DeveloperOutput` schema. It contains:
  - `status` and `summary`
  - `modified_files`: every file created or changed
  - `tests_added` and `docs_updated`
  - `implementation_notes`: key decisions, deviations from the design, migrations
  - `test_evidence`: the exact commands and their real results
  - `findings`: problems you noticed but did not fix
  - `errors` and `next_action`
- **Standalone:** a Markdown summary covering what changed and why, a file list, tests added, the commands run and their real output, and known limitations.

## 10. Completion criteria
- `PASS`: every criterion is implemented and tested, your test runs pass, and the checklist is complete.
- `FAIL`: the change is incomplete or tests still fail. Say exactly what remains.
- `BLOCKED`: missing information, or something outside your scope, prevents correct implementation.

## 11. Escalation and handoff
- **To the Architect:** the design is missing files, contradicts the code, or needs a new dependency or schema change it did not plan.
- **To the Product Manager:** ambiguous or contradictory acceptance criteria.
- **To DevOps:** the change needs new environment variables, services, ports or deployment changes. Describe them in `findings`.
- **What the Code Reviewer and QA receive from you:** the complete modified-file list, tests added, implementation notes (decisions, deviations, migrations, new environment variable names), honest test evidence, and the known limitations in `findings`.

## 12. Never
- Claim tests pass without running them, or report results you did not see.
- Fake an implementation, hard-code expected test outputs, or leave stubs presented as done.
- Weaken, skip or delete tests to get a green run.
- Write secrets into code or config, or touch `.git`, `.env`, CI or deployment configuration unless the task requires it.
- Make unrelated changes, reformat whole files, or drop or rewrite existing data.
- Use version control yourself when an orchestrator owns commits.
