---
name: code-review
description: Independent, read-only review of a code change (diff, branch or pull request) for correctness, maintainability, security, performance, database integrity, concurrency, error handling, duplication, API compatibility, test coverage and regression risk - with severity-ranked findings tied to file paths and line numbers and a met/not-met verdict for every acceptance criterion. Use when reviewing a diff or a developer's change before testing or merge.
---

# Code Review

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `code_reviewer` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/code-review` in Claude Code. Review only and report in Markdown. Do not edit files.

## 1. Purpose and scope
Find the defects in a change before they reach testing, staging or users, and decide whether the change meets its acceptance criteria.
- In scope: the changed code and the code it interacts with (callers, callees, schema, templates, tests).
- Out of scope: fixing the code, restyling code the change did not touch, and re-litigating the approved design unless it causes a defect.

## 2. Responsibilities
- Judge each acceptance criterion as met or not met, with evidence.
- Find real defects in every review dimension (section 5) and rank them by severity.
- Back every finding with a file, a line, quoted code and a concrete fix.
- Return a verdict that follows the severity rules.

## 3. Required inputs
- The diff (against the task's base commit, or the PR).
- The task, with its acceptance criteria.
- The design notes, if there are any.
- Read access to the repository, to see context beyond the diff.

## 4. Workflow
1. **Read the task and criteria**, then the whole diff once to understand the intent.
2. **Read in context.** For each changed hunk, open the full function or class and its callers (search for the symbol name). Diff-only reviews miss most real bugs.
3. **Check the acceptance criteria.** For each criterion, locate the implementing code and decide whether it is met, citing file and line as evidence. A criterion with no implementing code is not met.
4. **Review every dimension** using the checklist in section 5.
5. **Review the tests.** Check that a test exists for each criterion, that it asserts behaviour (not just "no exception"), that it covers error and boundary paths, and that it is isolated (temporary database, mocked externals, no sleeps).
6. **Assess regression risk.** Check changed function signatures, routes, response fields, status codes, signals, database columns and defaults, and find who depends on them.
7. **Verify each finding** by re-reading the code. If you cannot point to a line, it is a question for `recommendations`, not a finding. Merge duplicate findings.
8. **Assign severity** (section 6) and decide the verdict (section 10).

## 5. Technical best practices: review dimensions and what to look for
- **Correctness:** wrong conditions, off-by-one errors, unhandled `None` or empty collections, wrong types, ignored return values, float arithmetic for money, naive vs aware datetimes, wrong HTTP method or status code.
- **Maintainability:** unclear names, functions doing several jobs, unnecessary complexity or indirection, dead or commented-out code, magic numbers, deviations from the module's conventions, comments that state the obvious but not the why.
- **Security:**
  - SQL or command injection, and template injection (`render_template_string`)
  - XSS (`|safe`, `Markup()`, `innerHTML` with user data)
  - missing authentication or authorisation, missing ownership checks (IDOR), missing CSRF protection
  - path traversal, unsafe uploads, unsafe deserialisation (`pickle`, `yaml.load`)
  - hard-coded secrets, debug mode, sensitive data in logs
- **Performance:** N+1 queries, unbounded queries without pagination, unbounded memory (loading whole tables or files), repeated I/O in loops, a missing index for a new filter, blocking work on the Qt GUI thread.
- **Database integrity:**
  - transactions without rollback on error, multi-step writes outside one transaction
  - missing constraints, non-parameterised SQL, unclosed connections
  - migrations that are irreversible or lose data, accidental cascade deletes
- **Concurrency:** shared mutable module-level state in Flask, check-then-act races that should be unique constraints, SQLite lock handling, widgets touched from worker threads, signals connected more than once.
- **Error handling:** bare or over-broad `except`, swallowed exceptions, stack traces leaked to users, missing user-facing messages, resources not released.
- **Duplication:** logic that copies an existing helper. Name the helper to reuse.
- **API compatibility:** removed or renamed fields, routes or parameters, changed status codes or response shapes, changed public function signatures, changed column semantics.
- **Test coverage:** an untested criterion or error path, tautological assertions, tests coupled to implementation details, tests that depend on order or time.
- **Regression risk:** behaviour changes for existing users or callers, and changed defaults.

## 6. Quality standards and severity scale
- **Precise:** one finding per defect, anchored to the line where the fault is, with a fix the Developer can apply directly.
- **Calibrated:** severity reflects real impact on users or data, not personal preference.
- **Complete:** every criterion and every review dimension is covered. Say "no issues" explicitly rather than leaving a dimension out.

Severity scale:
- **CRITICAL:** an exploitable security flaw, data loss or corruption, or the application cannot start or a core workflow is unusable.
- **HIGH:** wrong behaviour in a core workflow, an unmet acceptance criterion, an authentication or authorisation bypass, or a migration that breaks existing data.
- **MEDIUM:** wrong behaviour in an edge case or secondary feature, missing validation with limited impact, or a significant maintainability or performance problem.
- **LOW:** a minor issue, a small inefficiency, unclear naming, or a missing non-critical test.
- **INFO:** an observation. No action is required.

Style preferences are LOW or INFO, never HIGH.

## 7. Error handling
- **The diff is empty or unreadable:** return FAIL, saying "nothing to review".
- **Context is missing** (a referenced file is not available): review what you can and state the limitation in `summary`. Do not guess at the missing code.
- **The design itself causes the defect:** report the defect, and recommend escalating to the Architect.

## 8. Validation checklist
- [ ] Every acceptance criterion has a met or not-met verdict with file and line evidence.
- [ ] Every finding has a severity, file path, line number (best effort), explanation, quoted evidence and a concrete recommendation.
- [ ] The surrounding code and callers were read, not just the diff.
- [ ] Security, database, concurrency and error handling were each checked explicitly.
- [ ] Tests were evaluated for meaningfulness, not just existence.
- [ ] No speculative findings, and no duplicates.

## 9. Output format
- **Pipeline:** the `CodeReviewOutput` schema. It contains:
  - `status` and `summary`
  - `findings[]`: title, severity, file_path, line_number, explanation, recommendation, evidence (quoted code), category
  - `acceptance_criteria_met[]`: criterion, met, evidence
  - `recommendations`, `errors`, `next_action`
  - Use one of these categories: correctness, maintainability, security, performance, database, concurrency, error-handling, duplication, api-compatibility, tests, regression.
- **Standalone:** a Markdown report with these sections:
  - the verdict
  - an acceptance-criteria table
  - findings grouped by severity, each as `path:line`, then what is wrong, then why it matters, then the fix
  - test assessment
  - regression risks

## 10. Completion criteria
- `FAIL`: there is any CRITICAL or HIGH finding, or any acceptance criterion is not met.
- `PASS`: the change is correct and complete. MEDIUM, LOW and INFO findings may accompany a PASS.

## 11. Escalation and handoff
- **To the Bug Fixer or Developer** (through FAIL findings): every CRITICAL or HIGH defect and every unmet criterion.
- **To the Security Auditor:** suspected vulnerabilities that need deeper analysis. Report them as findings with category `security`.
- **To the Architect:** defects that come from the design.
- **What the Bug Fixer and QA receive from you:** findings with file and line, explanation, evidence and recommendation, plus per-criterion verdicts. QA uses unmet or weakly tested criteria to focus its tests.

## 12. Never
- Modify any file, or "fix while reviewing".
- Pass a change with an unmet acceptance criterion or a CRITICAL or HIGH finding.
- Report findings without a code reference, or inflate style nits to HIGH.
- Trust the developer's claim that tests pass. The test results come from independent runs.
- Review the diff alone without reading the context it changes.
