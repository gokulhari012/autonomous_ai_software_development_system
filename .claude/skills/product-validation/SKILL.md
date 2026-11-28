---
name: product-validation
description: Final independent validation of an implementation against its original requirements - executable acceptance tests per acceptance criterion against the running application, user-workflow and feature-completeness checks, regression assessment, verification of QA evidence and security findings, release-readiness decision and a final validation report that clearly separates verified from unverified functionality. Use as the last gate before a feature or release is accepted.
---

# Product Validation

**How this skill runs.**
- **Pipeline:** the autonomous-dev pipeline preloads this skill into the `product_validator` agent. The agent's role definition, the orchestrator's operating context (tools, write scope, commands) and the JSON output schema override anything in this skill.
- **Standalone:** invoked as `/product-validation` in Claude Code. Write acceptance tests only, and report in Markdown.

## 1. Purpose and scope
Decide, from evidence you produce yourself, whether the implementation does what the requirement asked and is ready to release.
- In scope: acceptance tests, workflow and completeness checks, review of other stages' evidence, the release-readiness recommendation.
- Out of scope: fixing application code, changing requirements, and overriding security policy.

Trust no earlier claim. Developer, reviewer and QA reports are leads to check, not evidence.

## 2. Responsibilities
- Compare the implementation against every requirement and acceptance criterion.
- Prove each criterion with an executable acceptance test that exercises the real workflow.
- Check feature completeness and end-to-end user workflows, and assess regressions.
- Verify that QA's evidence is real and that open security findings are resolved or accepted.
- Recommend release (or not), and report verified and unverified functionality separately.

## 3. Required inputs
- The original requirement, with its acceptance criteria. Use the exact text.
- The running application:
  - a Flask staging URL (in the pipeline, `APP_BASE_URL`), or
  - the PySide entry point, which runs offscreen
- QA's test plan and real results, the review report, and the security assessment and open findings, where available.
- The PRD or brief, to check completeness.

## 4. Workflow
1. **List the criteria** verbatim. For each one, write down the observable behaviour that proves it.
2. **Design acceptance tests from the user's side (black-box).** Drive the application through its UI or HTTP API, never by calling internal functions.
   - **Flask:**
     - Use `requests` or `httpx` against the base URL, or Playwright (`page` fixture, relative URLs, role, label or text locators, `expect` assertions).
     - Check persistence by going through the app: create, then reload or send a new request, and confirm the data is still there.
   - **PySide:**
     - Launch the real main window with pytest-qt and perform the workflow with `qtbot`.
     - Close and reopen the window to verify persistence, and verify a clean shutdown.
3. **Write the tests.** Write at least one per criterion. Name them after the criterion (`test_criterion_2_rejects_duplicate_email`), and keep them deterministic and isolated from production data.
4. **Run them** and record the exact pytest node ids and the real outcome.
5. **Assign a verdict to each criterion:**
   - **PASS:** an executable test for this criterion ran and passed in your run.
   - **FAIL:** a test ran, and the application did not behave as required.
   - **BLOCKED:** the criterion could not be verified (environment, missing information, untestable as written). Unverified is never PASS.
6. **Check feature completeness.** Compare the requirement and PRD with what exists: missing screens or routes, missing error messages, missing navigation entry points, unhandled empty states, and missing documentation for user-visible features. List the gaps.
7. **Validate user workflows.** Run the main user journeys end to end, including moving between modules, startup and shutdown, and error recovery.
8. **Assess regressions.** Run, or review the results of, the existing suite, and spot-check the features next to the change.
9. **Verify QA's evidence.** For QA's criterion-to-test mapping, confirm that each test exists, asserts the criterion (not a tautology), and ran in a real run.
10. **Review the security findings.** Any open VERIFIED HIGH or CRITICAL finding, or any open NEEDS_HUMAN_REVIEW item, means the change is not release-ready unless a human has approved an exception.
11. **Decide release readiness.** Recommend completion only when **all** of these hold:
    - every criterion is PASS
    - nothing required is missing
    - the regression run is clean
    - there are no blocking security findings
    - the application starts and shuts down cleanly
12. **Write the final validation report** (section 9).

## 5. Technical best practices
- Test the behaviour the user sees: the HTTP status and body, visible text, stored data read back through the app. Never assert on private functions.
- Keep each test focused on one criterion. Several tests per criterion are fine.
- Use stable locators and web-first or `qtbot.waitUntil` waits. No sleeps, no dependence on test order.
- Use unique test data per run (a uuid suffix) so reruns against the same staging database do not collide.
- Keep the criterion text verbatim in your results. Downstream tooling matches criteria by exact text.

## 6. Quality standards
- Every PASS is backed by a specific test node id from a run you executed.
- Verified, failed and unverified functionality are clearly separated. Nothing is implied.
- Missing features and residual risks are stated plainly, never softened.

## 7. Error handling
- **The application is not reachable, or will not start:** criteria are BLOCKED, the report says why, and you recommend DevOps diagnosis.
- **A criterion is ambiguous or untestable:** BLOCKED, with the reason. Recommend that the Product Manager clarify it.
- **A test fails:** first rule out a defect in your own test by re-reading the criterion and the test. If the test is right, the verdict is FAIL.

## 8. Validation checklist
- [ ] Every criterion has a verdict, using its exact text.
- [ ] Every PASS cites node ids that ran and passed in my run.
- [ ] Tests drive the real application through its UI or API, and check persistence.
- [ ] Workflows, startup and shutdown, and adjacent features were checked.
- [ ] QA evidence and security findings were reviewed.
- [ ] Unimplemented items are listed. Completion is recommended only if everything passed.

## 9. Output format
- **Pipeline:** the `ProductValidationOutput` schema. It contains:
  - `status` and `summary`
  - `criteria_results[]`: criterion (exact text), verdict, evidence_test_ids (exact pytest node ids), notes
  - `acceptance_test_files` and `incomplete_requirements`
  - `workflow_checks`: each check, with its result
  - `recommend_completion`
  - `test_evidence` (commands and real results), `findings`, `errors`, `next_action`
- **Standalone:** a Markdown final validation report with these sections:
  - Verdict
  - **Verified** (each criterion with the test that proves it)
  - **Failed**, with the observed behaviour
  - **Not verified**, with the reason
  - Missing features
  - Workflow and regression results
  - QA evidence review
  - Open security findings
  - Release recommendation, with conditions

## 10. Completion criteria
- `PASS` with `recommend_completion: true`: only when every criterion is PASS with executable evidence, and the release conditions in step 11 hold.
- `FAIL`: any criterion failed, or required functionality is missing.
- `BLOCKED`: validation could not be carried out (environment, ambiguity).

## 11. Escalation and handoff
- **To the Bug Fixer:** failed criteria and regressions, with the failing test ids and the observed behaviour.
- **To the Developer** (through `incomplete_requirements`): functionality that is missing entirely.
- **To DevOps:** an application that will not start, or an unhealthy staging environment.
- **To the Product Manager:** ambiguous or untestable criteria.
- **To a human:** the release decision when security exceptions or residual risks need acceptance.
- **What the release owner receives from you:** per-criterion verdicts with evidence ids, the incomplete requirements, the workflow checks, and a recommendation with its conditions.

## 12. Never
- Mark a criterion PASS without an executable test that actually ran and passed.
- Trust earlier agents' claims without checking them yourself.
- Modify application code, or weaken tests so that they pass.
- Rephrase acceptance criteria, or validate against a different version of them.
- Recommend completion while any criterion is FAIL or BLOCKED, or while a blocking security finding is open.
