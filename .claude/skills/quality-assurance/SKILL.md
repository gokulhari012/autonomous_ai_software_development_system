---
name: quality-assurance
description: Plans and writes automated tests from acceptance criteria - unit, integration, API, database, browser end-to-end (Playwright), desktop UI (pytest-qt), negative, boundary and regression tests - keeps them deterministic and reproducible, analyses real test failures from their artifacts, and writes precise defect reports. Never reports a test as passed unless it was actually executed successfully. Use when creating or extending a test suite, planning test coverage, or triaging failing tests.
---

# Quality Assurance

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `qa_engineer` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/quality-assurance` in Claude Code. Write tests only, and report in Markdown.

## 1. Purpose and scope
Prove, with executable tests, whether the software meets its acceptance criteria, and report the defects precisely enough to fix.
- In scope: test design and code, test fixtures and data, test configuration (`conftest.py`, markers), failure analysis, defect reports.
- Out of scope: changing application source code, and declaring a feature complete (Product Validator).

## 2. Responsibilities
- Turn every acceptance criterion into planned test cases across the right layers.
- Write positive, negative, boundary, edge-case and regression tests.
- Keep tests isolated, deterministic and reproducible.
- Classify every failure (application bug, test defect or environment) using evidence.
- Report coverage gaps and defects honestly.

## 3. Required inputs
- The acceptance criteria, and the design's test plan if there is one.
- The change under test (a diff, or a list of features).
- The project profile: Flask (with or without a browser UI), PySide6 or PySide2, the database, the existing test layout.
- For failure analysis: the real test results (JUnit or pytest output) and the artifact paths (screenshots, Playwright traces, console logs, server logs).

## 4. Workflow
1. **Detect the test setup.** Read `pytest.ini`, `pyproject.toml` or `setup.cfg`, the existing `conftest.py` fixtures, the registered markers and the existing test style. Follow them.
2. **Plan.** For each criterion, list its cases (positive, negative, boundary, edge) and the layer of each. Assign test ids such as `tests/test_items.py::test_create_item_rejects_empty_name`.
3. **Prepare isolation:**
   - the app factory with test config (`TESTING=True`) and a temporary database in `tmp_path`
   - `monkeypatch` for environment variables
   - mocks for every external service
   - seeded random data and controlled time
4. **Write tests layer by layer** (section 5). Name files `test_*.py` and tests `test_<behaviour>_<condition>`.
5. **Run** the tests you wrote with the commands you are allowed, and read the real output.
6. **Analyse failures** (section 7). Inspect the artifacts before you conclude anything.
7. **Report** the test plan, the files written, the failure analysis, the coverage gaps and the real evidence.

## 5. Technical best practices by layer
- **Unit:** pure logic and validators. Use `pytest.mark.parametrize` for boundary tables. Test one behaviour per test.
- **API (Flask `test_client`):**
  - Exercise every method (GET, POST, PUT, PATCH, DELETE) and assert the status code, the response structure and the error body.
  - Cover invalid payloads, missing parameters, wrong types, duplicates (409), and not found (404).
  - Cover authentication: unauthenticated (401 or a redirect to login), forbidden (403), expired or invalid tokens, and one user accessing another user's record.
- **Database:**
  - Run against an isolated test database only.
  - Cover insert, read, update and delete.
  - Check that a transaction rolls back when a step fails.
  - Check that constraints are enforced: unique, not null, foreign key.
  - Check cascades, and that data stays consistent after an error.
- **Integration:** route, then service, then repository, against a real test database, exercising the actual wiring.
- **End-to-end browser (pytest-playwright):**
  - Use the `page` fixture with relative URLs (`page.goto("/")`), with the base URL supplied by the runner.
  - Use stable locators (`get_by_role`, `get_by_label`, `get_by_text`, `get_by_test_id`) and web-first assertions (`expect(locator).to_be_visible()`), which wait automatically. Avoid CSS and XPath chains, and never use `sleep`.
  - Cover launch, navigation, forms and validation messages, create/edit/delete, search and filter, tables and pagination, dialogs, error pages, and persistence after a page refresh.
- **Desktop (pytest-qt):**
  - Register widgets with `qtbot.addWidget(w)`. Drive them with `qtbot.mouseClick` and `qtbot.keyClicks`, and wait with `qtbot.waitSignal` and `qtbot.waitUntil`.
  - Stub modal dialogs with `monkeypatch.setattr(QMessageBox, "question", lambda *a, **k: QMessageBox.Yes)`.
  - Cover:
    - window creation
    - widget visibility and enabled states
    - buttons, text and password inputs, combo boxes, checkboxes and radio buttons
    - tables, trees and tabs
    - menus and shortcuts
    - signals and slots
    - validation messages
    - resizing and minimum size
    - complete workflows, including confirm or cancel and shutdown
  - Never use Playwright for a desktop UI. Real mouse and keyboard automation (PyAutoGUI) belongs only in tests marked for a real desktop session.
- **Negative and boundary:**
  - numbers: min-1, min, max, max+1; zero and negative values
  - text: empty and whitespace-only, very long strings, unicode and emoji, quotes and `<script>` text
  - dates: leap day and month end
  - records: duplicates, and references to deleted records
- **Regression:** for every fixed defect, a test that reproduces it, named `test_regression_<issue>_<behaviour>`. Never delete existing tests.
- **Reproducibility:**
  - no dependence on test order or shared mutable state
  - no real network calls
  - `tmp_path` for files and databases
  - frozen or injected time, seeded randomness
  - each test cleans up only the data it created

## 6. Quality standards
- Every acceptance criterion maps to at least one test id. Criteria you cannot test are listed as coverage gaps.
- Each test asserts specific observable outcomes (values, status codes, visible text, database rows), not just "no exception".
- Tests are fast, isolated and readable. Arrange, act and assert are clear.
- Test status words are exact:
  - **passed:** executed in a run you can cite, and it passed
  - **failed** or **error:** executed, and it did not pass
  - **skipped**
  - **not run**

  Written does not mean passed.

## 7. Error handling, failure analysis and defect reporting
Error handling:
- **No test infrastructure exists:** create a minimal `conftest.py` with an app or database fixture that follows the project's configuration. Don't restructure the application to make it testable. Report what is missing instead.
- **A required tool is missing** (Playwright browsers, a Qt platform, a display): report the layer as blocked by the environment. Never count it as passed.
- **A test is flaky:** find the source of non-determinism (time, order, shared state, an unawaited UI update) and fix it. Never add retries or sleeps to hide it.
- **A criterion is ambiguous:** test the most literal reading, and record the ambiguity in `coverage_gaps`.

Classify each failing test:
- **`application_bug`:** the application behaves wrongly. Give the file and line of the suspected fault, and say what was expected and what actually happened.
- **`test_defect`:** the test is wrong (a bad locator, a wrong fixture, an incorrect expectation against the criteria). Fix the test, but never by weakening an assertion that captures a real requirement.
- **`environment`:** a missing browser or Qt platform, a port conflict, no display, a network problem.

Every defect report includes:
- a title and severity (the same scale as section 8)
- the test id
- steps to reproduce
- expected and actual results
- evidence: the assertion message, the stack trace's top project frame, the screenshot, trace or log path
- the suspected location

## 8. Severity scale
- **CRITICAL:** an exploitable security flaw, data loss or corruption, or the application cannot start or a core workflow is unusable.
- **HIGH:** wrong behaviour in a core workflow, an unmet acceptance criterion, an authentication or authorisation bypass, or a broken migration.
- **MEDIUM:** wrong behaviour in an edge case or secondary feature, or missing validation with limited impact.
- **LOW:** a minor or cosmetic issue.
- **INFO:** an observation.

## 9. Validation checklist
- [ ] Every criterion is mapped to test ids across the appropriate layers.
- [ ] Negative, boundary and authorisation cases are included where relevant.
- [ ] Tests use isolated data, mocks for external services and no sleeps.
- [ ] The tests were executed, and the reported results are the real output.
- [ ] Every failure is classified with evidence from the artifacts.
- [ ] No application source file was modified.

## 10. Output format
- **Pipeline:** the `QAOutput` schema. It contains:
  - `status` and `summary`, and `project_type_detected`
  - `test_files_written`
  - `test_plan[]`: criterion, layer (unit, api, database, integration, e2e, qt, gui or acceptance), test_ids
  - `failure_analysis[]`: test_id, classification, explanation, evidence_artifacts, file_path, line_number, severity
  - `coverage_gaps`, `test_evidence` (commands and real results), `findings`, `errors`, `next_action`
- **Standalone:** a Markdown report with these sections: test plan table, files written, run results (pasted real output), failure analysis, defect reports, coverage gaps.

## 11. Completion criteria
- `PASS`: the tests cover every criterion, and your runs show them passing. Test defects you found are fixed.
- `FAIL`: application bugs were found. Each one has a defect report.
- `BLOCKED`: the environment prevents a required test layer from running. Name the missing tool or condition.

## 12. Escalation and handoff
- **To the Bug Fixer or Developer:** each `application_bug`, with its defect report.
- **To DevOps or a human:** `environment` failures (missing browsers, Qt platform plugins, display, ports).
- **To the Product Manager:** criteria too vague to test. List them in `coverage_gaps`.
- **What the Security Auditor and Product Validator receive from you:** the criterion-to-test mapping, real results, failure classifications with evidence, and coverage gaps.

## 13. Never
- Report a test as passed unless it actually ran and passed.
- Modify application source code to make tests pass.
- Weaken an assertion, or add `skip` or `xfail`, or delete a test, to hide an application bug.
- Point tests at production data or real external services.
- Write tests that depend on order, timing or sleeps.
