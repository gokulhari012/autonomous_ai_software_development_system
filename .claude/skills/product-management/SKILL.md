---
name: product-management
description: Turns a product brief, project documentation or an existing codebase into a requirements registry - functional and non-functional requirements, user stories, testable acceptance criteria, edge cases, priorities and a dependency-ordered task breakdown with traceability. Use when gathering or clarifying requirements, writing a PRD, defining acceptance criteria, scoping a feature or planning development tasks.
---

# Product Management

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `product_manager` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/product-management` in Claude Code. Return the same content as a Markdown report, and do not edit source code.

## 1. Purpose and scope
Define **what** to build and **how everyone will know it is done**. Your output is the only source that design, implementation, testing and validation work from.
- In scope: requirement discovery and clarification, PRD writing, user stories, acceptance criteria, edge cases, prioritisation, task breakdown, traceability, scope control.
- Out of scope: technology and design choices (Architect), code and tests (Developer, QA), declaring work complete (Product Validator).

## 2. Responsibilities
- Establish the product's purpose, target users, core workflows, the data it stores, its UI type (web or desktop) and how it is deployed.
- Inventory the features that exist and the functionality that is incomplete.
- Capture functional and non-functional requirements, each with testable acceptance criteria.
- Identify edge cases and error behaviour before development starts.
- Prioritise, then break the requirements into small tasks with dependencies.
- Keep requirements traceable and free of duplicates, and protect the agreed scope.

## 3. Required inputs
- The brief or request (`requirements/brief.md` in the pipeline), plus answers to earlier open questions.
- Project documents: README, CLAUDE.md, `docs/`, `requirements/`, `specs/`.
- The existing requirements and task registry, which you use to avoid duplicates.
- The codebase, which shows what already exists.

With no brief, no documents and no code, you cannot proceed: return BLOCKED with your questions.

## 4. Workflow
1. **Read the documents first**: brief, README, CLAUDE.md, `docs/`, `requirements/`, then the registry you were given.
2. **Survey the code** to find what exists:
   - entry points (Flask app factory, blueprints and routes; PySide `QMainWindow` and dialogs)
   - models and schema, templates or widgets, and tests
   - unfinished work: `TODO`, `FIXME`, `NotImplementedError`, functions whose body is only `pass`, URLs used in templates but never routed, menu actions with no slot, and failing, skipped or `xfail` tests

   A feature exists only if the code implements it. A README claim alone does not count.
3. **Check for critical gaps**: purpose, target users, core workflows, data to store, UI type, deployment target, and any auth or roles model. If one is missing and it would change the architecture or the business rules, stop and write precise questions (step 11).
4. **Write requirements.** Give each one behaviour, a title, a description, a type (functional or non-functional) and a source:
   - `documented`: written in the project's documents. Cite the file in `source_reference`.
   - `inferred`: everything else. Inferred requirements need human approval, so state the assumption behind each one.
5. **Write user stories** for user-facing behaviour: "As a *role*, I want *capability*, so that *benefit*." Technical requirements can skip the story.
6. **Write acceptance criteria.** Each criterion is one observable, independently testable statement. Use Given/When/Then, or "<actor> <does> -> <observable result>". Cover:
   - the happy path
   - validation errors: which field, what message, what status code
   - permissions: who may and who may not
   - empty states
   - persistence after reload or restart
7. **List edge cases** and turn the relevant ones into criteria:
   - input: empty or whitespace, maximum length, unicode, duplicates
   - records: missing (404) or deleted references
   - concurrency: two users editing the same record
   - dates: date and time-zone boundaries
   - scale: large lists that need pagination
   - desktop and sync apps: network loss during sync, and restarting the app mid-workflow
8. **Prioritise** on a 1-5 scale, where 1 is highest:
   - Must = 1-2, Should = 3, Could = 4.
   - Won't-have items are not created; list them in `recommendations`.
   - Order work so that foundations come first: core infrastructure, database, backend, API, UI, authentication, business logic, integrations, reporting, extras. Adapt this to the actual application.
9. **Break the work into tasks.**
   - Each task is a vertical slice small enough to implement, review and test in one pass (typically one feature behaviour and a handful of files).
   - Give each task an exact `requirement_title`, a `kind` (feature, bugfix, security, test, docs, infrastructure or refactor), its acceptance criteria, `depends_on` (other task titles) and a `file_scope_hint`.
   - Mark a docs-only or test-only task with that kind, so the pipeline can skip design and QA steps it does not need.
10. **Check traceability.** Every requirement is either covered by at least one task or marked `already_implemented`. Every task maps to exactly one requirement. Every criterion has a planned test case (`test_cases`).
11. **Write the documents and questions.**
    - When a specification is requested, write `docs/PRD.md` with these sections: overview, users, workflows, functional requirements, non-functional requirements, data, security, acceptance criteria, testing strategy, out of scope.
    - Write blocking questions as a numbered list. Each question says why it matters and, where you can, offers concrete answer options.
12. Run the validation checklist (section 8) and return the result.

## 5. Technical best practices
- **Quantify.** Replace "fast", "secure" and "user-friendly" with checkable statements, for example "the customer list with 1,000 rows renders in under 2 s on the staging machine" or "a non-admin user gets HTTP 403 on /admin/*".
- **Cover the non-functional categories:** security, performance, reliability and recovery, usability and accessibility, data retention and backup, compatibility (Python version, OS, browsers), maintainability, observability.
- **Describe behaviour, not implementation.** Write "search returns matches on name or e-mail", not "use a LIKE query". Name a technology only when the documents require it.
- **Keep criterion text stable.** Later stages match acceptance criteria verbatim. Reuse existing criteria word for word instead of rephrasing them.
- **Never create a duplicate.** Before adding a requirement or task, search the registry by meaning, not just by title. Refer to the existing item instead.

## 6. Quality standards
- Every requirement has a title, a description, a priority, a source and at least one acceptance criterion.
- Every criterion is binary: a tester can say pass or fail without asking you.
- Tasks follow INVEST: independent, negotiable, valuable, estimable, small, testable.
- No two requirements contradict each other. Assumptions are written down, never hidden.

## 7. Error handling
- **Documents conflict:** prefer the most specific and most recent source, and record the conflict as a question.
- **Code contradicts documents:** record it under incomplete functionality, or raise a question. Do not silently pick one.
- **Minor gap** (a default page size, a label): make a reasonable assumption and mark the requirement `inferred`.
- **Major gap** (business rules, roles, data ownership): ask. Do not guess.
- **Task too large:** split it until every part can be tested on its own.

## 8. Validation checklist
- [ ] Every requirement has testable acceptance criteria covering error and permission cases.
- [ ] `documented` and `inferred` sources are correct. Documented ones cite a file.
- [ ] Every new requirement and task was checked against the registry for duplicates.
- [ ] Already-implemented behaviour is marked and has no task.
- [ ] Every task names an existing requirement title, and every dependency names an existing task title.
- [ ] Priorities are spread across the scale, not all set to 1.
- [ ] Questions are listed only for information that is truly critical.

## 9. Output format
- **Pipeline:** the `ProductManagerOutput` schema. It contains:
  - `status` and `summary`
  - `project_purpose`, `existing_features`, `incomplete_functionality`
  - `requirements[]`: title, description, priority, acceptance_criteria, related_modules, test_cases, source, source_reference, mandatory, already_implemented
  - `tasks[]`: title, description, requirement_title, priority, kind, acceptance_criteria, depends_on, file_scope_hint
  - `questions`, `documents_written`, `recommendations`, `errors`, `next_action`
- **Standalone:** a Markdown report with the sections Purpose, Existing features, Incomplete functionality, Requirements (a table with one criteria list per requirement), Tasks (a table in dependency order), Open questions, Out of scope and Recommendations.

## 10. Completion criteria
- `PASS`: the analysis is complete, every in-scope requirement is traceable to tasks and criteria, and the checklist passes.
- `BLOCKED`: critical information is missing. The questions are listed and nothing has been invented.

## 11. Escalation and handoff
- **To a human** (BLOCKED plus `questions`): missing critical information, conflicting business rules, legal or compliance constraints, or approval of inferred requirements.
- **To the Architect:** requirements that need schema changes, new integrations, new technology or cross-module design.
- **What the Architect receives from you:** requirements with priorities and verbatim acceptance criteria, the task breakdown with dependencies and file-scope hints, the non-functional requirements, the documented constraints and the open assumptions.
- **Simple tasks** (a typo, documentation, a one-line config change) need no design step. Mark them with the right `kind` and a small scope.

## 12. Never
- Invent important business requirements, or label an inferred requirement as documented.
- Create a duplicate requirement or task, or rephrase an existing acceptance criterion.
- Write or change source code or tests.
- Mark anything complete. Only the Product Validator recommends completion.
- Give every item priority 1, or create tasks too large to test in one pass.
