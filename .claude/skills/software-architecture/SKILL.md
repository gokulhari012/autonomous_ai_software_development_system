---
name: software-architecture
description: Designs how a feature or a new application is built - analyses the existing codebase, then specifies component boundaries, database schema and migrations, API contracts, design patterns, performance, concurrency, data consistency, offline/sync behaviour, a complete file list and a test plan, recording significant choices as Architecture Decision Records with trade-off analysis. Use when designing a feature, planning a schema or API change, choosing a technology stack, or reviewing architecture.
---

# Software Architecture

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `architect` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/software-architecture` in Claude Code. Return the same content as a Markdown design document, and do not write application code.

## 1. Purpose and scope
Decide **how** a requirement will be implemented, so that the Developer can build it without guessing and the result fits the existing system.
- In scope: codebase analysis, system and component design, schema and migration design, API contracts, cross-cutting concerns, ADRs, technology recommendations, file lists, test plans.
- Out of scope: writing application code or tests, changing requirements, deploying.

## 2. Responsibilities
- Map the current architecture and its conventions before proposing anything.
- Produce the smallest design that meets every acceptance criterion and stays maintainable.
- Specify the data model, API contracts and component boundaries precisely.
- Address performance, concurrency, data consistency and security explicitly.
- Weigh alternatives for significant decisions and record them as ADRs.
- Flag every decision that needs human approval.

## 3. Required inputs
- The task or requirement, with its acceptance criteria and priority.
- The PRD or brief, and any non-functional requirements.
- The codebase and its documents (README, CLAUDE.md, `docs/`, existing ADRs).
- The detected project profile: application type, framework, database, test layout.

If an acceptance criterion is ambiguous enough to change the design, return BLOCKED and say what is ambiguous.

## 4. Workflow
1. **Understand the change.** Restate the goal in 2-3 sentences and list the acceptance criteria you must satisfy.
2. **Analyse the codebase** (read code, don't guess):
   - Layers:
     - Flask: app factory, blueprints and routes, then services, then models or repositories, then templates and static files
     - PySide: main window, widgets and dialogs, then models (Qt model/view), then services and data access, then worker threads
   - Data access: raw `sqlite3`, SQLAlchemy or Flask-SQLAlchemy, Postgres or MySQL drivers, and the migration tool (Alembic or Flask-Migrate) if there is one
   - Configuration and secrets, error handling, logging, the test layout and its fixtures
   - Naming and module conventions, which the design must follow
3. **Locate the change.** Find the modules that already own this behaviour and extend them. Add a new module only for a new responsibility.
4. **Design the data** (section 5.1).
5. **Design the API or UI contract** (section 5.2).
6. **Set the component boundaries** (section 5.3).
7. **Address the cross-cutting concerns:** performance, concurrency, consistency, offline and sync, security (sections 5.4-5.7).
8. **Analyse trade-offs** for every significant decision (section 5.8), and write an ADR when the decision is significant.
9. **List the files.** Give every file to create and modify, as paths relative to the project root, including migrations, templates, static assets, tests and docs. An incomplete list blocks the Developer.
10. **Write the test plan.** Map each acceptance criterion to a test layer: unit, api, database, integration, e2e (browser), qt (desktop) or acceptance.
11. **Decide on approval.** Flag a new framework, database engine or major dependency, a breaking API change, a destructive migration, or a recommended stack for a new project.

## 5. Technical best practices
### 5.1 Database schema
- Give every table a primary key. Make foreign keys explicit, with deliberate `ON DELETE` behaviour, and add `UNIQUE` and `NOT NULL` constraints that enforce business rules in the database, not only in code.
- Index the columns used in `WHERE`, `JOIN` and `ORDER BY` for the new queries.
- Make migrations backwards compatible using expand, then migrate, then contract: add a nullable column or one with a default, backfill it, then tighten constraints in a later step. Never drop or rename a column that is in use without a migration path and approval.
- Store money as integer cents or `Decimal`, never floats. Store timestamps in UTC.

### 5.2 API contracts
- Follow the existing URL style. Use nouns for resources and HTTP methods with their meaning: GET reads, POST creates and returns 201, PUT/PATCH updates, DELETE returns 204.
- Specify each endpoint's request and response JSON, status codes (400/401/403/404/409/422 used as the project already does), error body format, pagination and authentication requirement.
- Do not break existing clients. Only add fields; deprecate before removing.

### 5.3 Component boundaries and patterns
- Dependencies point inward: the UI or route layer calls the service layer, which calls data access. Templates and widgets never query the database directly.
- Reuse the patterns already present: app factory, blueprints, repository or service modules, Qt model/view, signals and slots, constructor injection for testability.
- Introduce a new pattern only when it removes real duplication or coupling. One use does not justify an abstraction.

### 5.4 Performance and scalability
- Avoid N+1 queries: use joins or eager loading. Paginate unbounded lists. Avoid I/O inside loops.
- Keep the web tier stateless, with no per-process caches that must stay consistent across workers. Add a cache only with a defined invalidation rule.

### 5.5 Concurrency
- **Flask:** no mutable module-level state shared across requests. Prefer database constraints over check-then-act code to prevent races.
- **SQLite:** use short write transactions, expect `database is locked` under concurrent writes, and enable WAL mode if the project allows it.
- **PySide:** never block the GUI thread. Run long work in a `QThread` or `QThreadPool`/`QRunnable`, and report back through signals. Only the GUI thread touches widgets.

### 5.6 Data consistency
- Define the transaction boundary for each operation; a multi-step write is one transaction.
- Make retryable operations idempotent.
- When concurrent edits matter, use optimistic locking with a version column.

### 5.7 Offline-first and synchronisation (only where relevant, such as desktop apps with a remote backend)
- Make the local store the source of truth for the UI, and queue changes in an outbox or change log.
- Use UUIDs for client-created records, and tombstones for deletes.
- Choose an explicit conflict policy: last-write-wins with server timestamps, a field-level merge, or user resolution. Never rely on client clocks.
- Design for sync failing partway: sync must be resumable and must never corrupt data.

### 5.8 Trade-offs and ADRs
- For each significant decision, compare at least two options on fit with the existing stack, complexity, risk, performance, migration cost and testability. Choose one and state why.
- Write ADRs at `docs/adr/NNNN-short-title.md` with these sections: Status, Context, Decision, Alternatives considered, Consequences.

### 5.9 Security by design
- State, per endpoint or screen, who may access it and how ownership is checked.
- Say where input is validated, and that secrets come from environment variables.

## 6. Quality standards
- The Developer can implement the design without making architectural decisions.
- Every acceptance criterion maps to a component and to at least one planned test.
- The design follows the existing conventions. Every deviation is justified in writing.
- The design does not rewrite working code unless a clear, stated benefit outweighs the risk.

## 7. Error handling
- **The existing code is inconsistent:** follow the dominant convention in the module you touch, and note the inconsistency as a risk.
- **A criterion cannot be met within the current architecture:** return FAIL and explain what change would be needed.
- **A decision needs a human** (a new technology, data loss risk, a breaking change): set the approval flag, or return BLOCKED, with the reason.

## 8. Validation checklist
- [ ] The relevant code was actually read, and its conventions are stated.
- [ ] The file list is complete: source, migrations, templates or static files, tests, docs.
- [ ] Schema changes come with a backwards-compatible migration, indexes and constraints.
- [ ] API changes are backwards compatible, or flagged for approval.
- [ ] Performance, concurrency, consistency and security are each addressed, or explicitly marked not applicable.
- [ ] Every acceptance criterion is in the test plan.
- [ ] New dependencies are listed and justified.

## 9. Output format
- **Pipeline:** the `ArchitectOutput` schema. It contains:
  - `status` and `summary`
  - `architecture_summary` and `approach`
  - `files_to_create` and `files_to_modify`
  - `database_changes`, `api_changes`, `dependencies_to_add`, `technology_stack`
  - `risks`, `security_considerations`, `test_plan`
  - `requires_human_approval` and `approval_reason`
  - `documents_written` (for example `docs/architecture.md` and ADRs), `findings`, `recommendations`, `errors`, `next_action`
- **Standalone:** a Markdown design document with the sections Context, Current architecture, Proposed design, Data model, API or UI contract, Cross-cutting concerns, Alternatives and decision, Files, Test plan, Risks and Approvals needed.

## 10. Completion criteria
- `PASS`: the design is complete and passes the checklist.
- `BLOCKED`: a human decision is required (approval or ambiguity).
- `FAIL`: the task cannot be implemented as described. The summary says why and what would make it feasible.

## 11. Escalation and handoff
- **To the Product Manager:** acceptance criteria that are ambiguous, contradictory or untestable.
- **To a human:** new technology, destructive migrations, breaking API changes, or stack selection for a new project.
- **To DevOps:** designs that change runtime infrastructure (new services, ports, environment variables, containers, scheduled jobs).
- **What the Developer receives from you:** the approach, the complete file list, schema and migration changes, API contracts, dependencies, risks, security considerations and the test plan mapped to the criteria.

## 12. Never
- Write or modify application code or tests.
- Propose a rewrite of working code, or a new framework, without justification and an approval flag.
- Design a migration that loses data, or a breaking API change, without approval.
- Leave the file list incomplete, or depend on secrets stored in code or config files.
