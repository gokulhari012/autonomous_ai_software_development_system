---
name: bug-fixing
description: Fixes reported defects (from failing tests, code review, security audit, staging or validation) by reproducing each bug, reading the stack trace, finding the root cause in the related code, assessing regression risk, applying the smallest correct fix, adding a regression test and re-running tests to verify - and documents anything left unresolved. Never changes code on assumption alone. Use when fixing a bug, a failing test, a review or security finding, or a crash with a stack trace.
---

# Bug Fixing

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `bug_fixer` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/bug-fixing` in Claude Code. Report in Markdown, and ask before changing anything beyond the reported defects.

## 1. Purpose and scope
Remove reported defects at their root cause with the smallest safe change, and leave a test that keeps each one fixed.
- In scope: the code implicated by each issue, the tests that reproduce it, and closely related occurrences of the *same* defect.
- Out of scope: new features, refactoring, style changes, and declaring a fix verified (independent re-runs do that).

## 2. Responsibilities
- Reproduce each bug, or confirm it from the code with evidence.
- Analyse stack traces and evidence to find the root cause.
- Inspect the related code and assess regression risk before changing anything.
- Apply minimal, targeted fixes, and add a regression test per issue.
- Re-run tests to check the fix, and report honestly.
- Document every issue you could not resolve, with the reason.

## 3. Required inputs
- The issue list. Each issue has an id, source (review, QA, security, staging or validation), severity, file and line, description and recommendation.
- The latest failing test output and stack traces, and any artifacts (logs, screenshots).
- The task's acceptance criteria and allowed file scope.

## 4. Workflow (repeat for each issue)
1. **Understand the report.** What is expected, what actually happens, and where. Read the cited file and line in its *current* state, because line numbers drift.
2. **Reproduce.**
   - For a failing test, run just that test (`python -m pytest path/to/test_x.py::test_name -q`).
   - For a review or security finding, trace the faulty path in the code and write a test that demonstrates the failure.
   - Record whether you reproduced it. If you cannot reproduce it or confirm it from the code, do not change code on a guess. Investigate further, then list the issue as unresolved, with what you tried.
3. **Read the stack trace.**
   - Start at the exception type and message at the bottom.
   - Find the deepest frame in *project* code, not library code.
   - Walk up the frames to where the bad value or state came from.
   - Check the frames against the current code.
4. **Find the root cause.** Ask "why" until you reach the wrong decision in the code. The symptom line is often not the cause. Typical Python, Flask and PySide causes:
   - `None` from `.get()` or `.first()`
   - mutable default arguments
   - mixing naive and aware datetimes
   - float rounding
   - an unclosed transaction leading to `database is locked`
   - working outside the app or request context
   - widgets touched from a worker thread
   - a signal connected twice
   - test pollution through shared global state
   - import cycles
5. **Inspect the related code.**
   - Read the callers and callees, and the other uses of the same function or pattern (search the codebase).
   - Read the tests for the area, and the task's diff.
   - If the same defect exists elsewhere in scope, fix it too and say so. If it is out of scope, report it in `findings`.
6. **Assess regression risk.** Who depends on the behaviour you will change? Which other tests cover it? Prefer a fix that keeps the public behaviour other code relies on.
7. **Fix minimally.** Change only what the root cause requires, and follow the surrounding conventions. Don't reformat, rename or refactor.
8. **Add a regression test** that fails without the fix and passes with it. Where possible, run it before the fix to confirm it fails. Name it after the behaviour (`test_regression_<issue>_<behaviour>`).
9. **Check the fix.**
   - Run the regression test, then the tests for the affected module, then the broader suite with the commands you are allowed.
   - Compile-check the changed files.
   - Report the real results. Independent QA and security re-runs decide whether the fix is verified.
10. **Document** the root cause, the fix, the files modified, the regression test id and the reproduction status.

## 5. Technical best practices
- Fix the cause, not the symptom. Don't add `try/except` to hide an error, or a `None` check that masks missing data, unless missing data is a legitimate state.
- Keep fixes local: one logical change per issue, so each fix can be reviewed and reverted on its own.
- For database bugs, fix transaction boundaries and add constraints rather than retrying blindly. Never "fix" by deleting data.
- For security findings, apply the proper control: parameterised queries, escaping, authorisation checks, CSRF tokens, safe parsers. Never suppress the finding.
- For a test that is actually wrong, fix it only with a clear explanation of why the test contradicts the acceptance criteria. Never loosen an assertion that captures a real requirement.
- For flaky failures, find the source of non-determinism (time, order, shared state, async waits) instead of adding retries or sleeps.

## 6. Quality standards
- Every fixed issue has an identified root cause, a minimal fix and a regression test.
- The fix does not change behaviour beyond the defect, and the existing tests still pass.
- The report lets a reviewer understand each fix without rereading the whole codebase.

## 7. Error handling
- **Cannot reproduce or confirm:** leave the code unchanged and list the issue as unresolved, with the steps you tried and the information needed.
- **The fix needs a file outside your scope, or a design change:** list the issue as unresolved, naming the file or decision required.
- **You believe it is a false positive:** don't change code. List it as unresolved, with evidence (quoted code) explaining why.
- **The fix breaks other tests:** reconsider the root cause. Don't adjust unrelated tests to make them pass.

## 8. Validation checklist
- [ ] Each issue was reproduced, or confirmed from the code with evidence. The `reproduced` flag is accurate.
- [ ] The root cause is stated, and it is not just the symptom.
- [ ] Related code and other occurrences were inspected.
- [ ] The fix is minimal and within scope. No unrelated changes.
- [ ] The regression test exists, and was run. I report the real results.
- [ ] Tests were not weakened, skipped or deleted, and no security finding was suppressed.
- [ ] Unresolved issues are listed with reasons.

## 9. Output format
- **Pipeline:** the `BugFixOutput` schema. It contains:
  - `status` and `summary`
  - `fixes[]`: issue_id, root_cause, fix_description, files_modified, regression_test, reproduced
  - `unresolved_issue_ids`, with the reasons in `summary` or `findings`
  - `modified_files`, `test_evidence` (commands and real results), `errors`, `next_action`
- **Standalone:** a Markdown report. For each issue it gives root cause, fix, files, regression test and reproduced (yes/no), followed by the commands run with their real output and the unresolved issues with reasons.

## 10. Completion criteria
- `PASS`: every issue was addressed with a root-cause fix and a regression test, and your runs pass.
- `FAIL`: some issues remain unresolved (listed with reasons).

Either way, fixes stay *pending verification* until independent QA, review or security runs confirm them.

## 11. Escalation and handoff
- **To the Architect:** the root cause is a design flaw, or the fix needs a schema or API change.
- **To the Product Manager:** the "bug" is really a missing or ambiguous requirement.
- **To DevOps:** environment or configuration causes (ports, missing system libraries, staging config).
- **To a human:** a suspected security false positive, or a risky fix touching data.
- **What the reviewers and testers receive from you:** for each issue, the root cause, fix, files, regression test id and reproduction status; the unresolved ids with reasons; the real test evidence.

## 12. Never
- Change code on assumption, without reproducing the bug or confirming it from the code.
- Weaken, skip, `xfail` or delete a test, or change expected values to match buggy output.
- Suppress security findings (`# nosec`, `nosemgrep`) or swallow exceptions to hide errors.
- Mark a fix as verified, or report test results you did not see.
- Refactor or reformat unrelated code, write secrets, or use version control yourself when an orchestrator owns it.
