# Lecture 08 answers

## Exercise

- STEP 1–3 decisions (pass / fail):
  - STEP 1 (reference run `step1-reference`): **pass**. 3 of 3 cases passed, citation rate 1.00, exit code 0.
  - STEP 2 (citation line deleted, run `no-citations`): **fail**. The ordinary tests still passed (30 passed), but the gate failed 3 of 3 cases (pass rate 0.00, citation rate 0.00) and exited with code 1. The gate stopped the change, as intended.
  - STEP 3 (line restored with `git restore`, run `restored`): **fail** in this one run. The difference to STEP 1 was empty and the instructions fingerprint was back to `28311a20723b`, but 1 of 3 cases (`lec02-lora`) failed, so the pass rate was 0.67. The reason is explained under "Notes" below.
- Why STEP 2 failed, based on the runs and traces:
  - Stage 0 found only one change: "Changed since baseline: Instructions" (fingerprint `28311a20723b` became `189ff346c6ad`). Tools, index, evaluation set and model were the same as in STEP 1, so the instruction change is the only cause.
  - The ordinary unit tests use a fixed test model, so they cannot notice that the real model stopped citing. Only the gate, which calls the real model, can see this.
  - In the traces, each case still ran `search_materials` once (searched ✓, no search error ✓). The search span returned 5 results, each with a citation label, for example "Lecture 1 · translated PDF p.34" and "Lecture 2 · Japanese source p.52".
  - The model received these labels but did not copy them into the answer. Without the instruction, it wrote page numbers only in free text, for example "According to Lecture 02 (pages 51 and 52)" and "Lecture 03 (specifically Part 2, page 12)". The gate's citation pattern does not accept this form, so the citation rule failed, and the expected-lecture rule failed with it in all 3 cases.
  - The content of the answers was still mostly correct. The failure is about **traceability**: a reader can no longer check the answer against a precise source. This is exactly the kind of silent regression that a quality gate must catch before release.
- Notes or questions:
  - STEP 3 shows that one run of 3 questions is not stable. After the restore, `lec02-lora` answered "According to Lecture 02 (p. 52 and p. 51)" in free text instead of the label, although the instructions were exactly the same as in STEP 1. The same configuration passed 9 of 9 questions in the 3-round run `main-model-3-rounds` (see Homework). So the STEP 3 failure is random variation of the model, not a problem with the restore.
  - This suggests two improvements: run important decisions with `--repeat 3` or more, and accept small variations in citation format, or ask the model to copy the label exactly.

## Homework

- Level (Basic / Implementation / Advanced): **all three levels** (Basic, Implementation and Advanced).

### Basic: fallback model

- What you did:
  - Ran `AIE_MODEL=gemini-3.1-flash-lite uv run --with mlflow==3.18.0 python -m app.gate --repeat 3 --name backup-model` without changing any code.
  - The STEP 1 run had only 3 questions, so I also ran the main model with `--repeat 3` (run `main-model-3-rounds`). This makes the comparison fair: 9 questions on each side.
  - I compared the runs recorded in MLflow (experiment `lec08-gate`), reading the parameters, metrics and `gate_result.json` of each run.
- Results:

| Measurement | Main model, `step1-reference` (3 questions) | Main model, `main-model-3-rounds` (9 questions) | Fallback model, `backup-model` (9 questions) |
|---|---|---|---|
| Model version | gemini-3.5-flash-lite | gemini-3.5-flash-lite | gemini-3.1-flash-lite |
| Pass rate | 1.00 | 1.00 ± 0.00 | **0.78 ± 0.19** (7 of 9) |
| Citation rate | 1.00 | 1.00 ± 0.00 | 0.78 ± 0.19 |
| Model responses per question | 2.33 | 2.33 | 2.00 |
| Searches per question | 1.33 | 1.33 | 1.00 |
| Latency in seconds (mean / median / maximum) | 3.2 / 3.4 / 4.0 | 2.7 / 2.3 / 4.2 | **5.7 / 4.9 / 12.6** |
| Input tokens (total / per question) | 10,172 / 3,391 | 30,353 / 3,373 | 20,044 / 2,227 |
| Output tokens (total) | 649 | 1,969 | 2,039 |
| Estimated cost (US dollars) | 0.0047 | 0.0140 | 0.0081 |

  - The 2 failures of the fallback were `lec03-loop` in round 2 and `lec02-lora` in round 3. Both answers were correct in content but had no citation in the label form ("According to page 12 of the lecture materials…").
  - The fallback searched only once per question. The main model searched a second time for `lec03-loop` in every round. This explains the lower token count and cost of the fallback.
  - The fallback was about 2 times slower on average (5.7 against 2.7 seconds), and its slowest answer took 12.6 seconds.
  - One rate-limit message appeared in each 3-round run. The gate waited 30 seconds and continued, and the search error rate stayed 0.00.
- Decision:
  - **Do not switch to gemini-3.1-flash-lite as an automatic fallback yet.** It failed the gate: 2 of 9 answers lost their citation, and it was slower. It is cheaper (about 42% lower cost), but in a learning-support agent an answer without a checkable source is the failure we care about most.
  - It is acceptable only as an emergency option during an outage of the main model, with a visible note that answers come from a backup model. Before making it the official fallback, the citation instruction should be adjusted for this model and the gate run again with `--repeat 3` until the pass rate is 1.00.
  - Because MLflow records the model version, a later change of the fallback model version will appear in stage 0, so this decision can be checked again whenever that version changes.

### Implementation: cited pages must come from the search

- What you did:
  - In `app/gate.py` I added a helper `cited_pages(answer)`. It reads every (lecture, page) pair cited in the answer. It uses the existing `CITATION` pattern, then follows lists such as `Lecture 2 · PDF p.51, p.52` and ranges such as `p.51–52`. Only the primary page counts in a linked citation such as "Japanese source p. 52 · translated PDF p.75", which is the same way `run_case` reads the search results.
  - A bare number after a comma ("p.52, 6 stages") is not treated as a page, and a "range" longer than 20 pages is ignored, to avoid false alarms.
  - `check_answer` now returns a new rule `cited_pages_retrieved`: every cited page must be in `retrieved`. When there is no citation, this rule has nothing to check, because the citation rule already fails in that case.
  - I added the display name "Cited pages" to `CHECK_NAMES`, and a new metric `cited_pages_rate` that is recorded in MLflow next to the other rates.
  - I added 2 tests in `tests/test_gate.py`. The first covers a single page, an invented page, a list, a range, the wrong lecture, a linked citation, a bare number and no citation. The second runs a full case with a fake model that cites page 99 and checks that the case fails.
- Results:
  - `uv run pytest -q`: **32 passed** (30 before, plus the 2 new tests).
  - `check_answer('Lecture 2 · translated PDF, p. 52', …, {(2, 52)})` gives `'cited_pages_retrieved': True`.
  - `check_answer('Lecture 2 · translated PDF, p. 99', …, {(2, 52)})` gives `'cited_pages_retrieved': False`. In this example all 4 old rules are still True, so without the new rule an invented page would have passed.
  - The full gate (run `new-rule`, commit `95f5de1`): **pass**, 3 of 3 cases, `cited_pages_rate` 1.00, exit code 0. Every page the model cited (Lecture 1 p.34, Lecture 2 p.52, Lecture 3 p.12) was among the pages that search returned.
  - I also checked the cited pages of all 27 answers in the earlier runs (from `gate_result.json`). Every answer that had a citation cited only pages that search had returned, so the new rule would not have caused false failures in those runs.
- Notes or questions:
  - One limit remains: the rule checks that a cited page was **retrieved**, not that the page really **supports** the sentence. A model could still cite a retrieved but unrelated page. A next step would be to compare the claim with the text of the cited page.

### Advanced: GitHub Actions as a pull request gate

- What you did:
  - Created `.github/workflows/gate.yml` from `lectures/08/gate.yml` on the `lec08` branch with the GitHub web editor (the file is the same as the template). Then I ran `git pull` in the Codespace.
  - Added the repository secret `GEMINI_API_KEY` under Settings → Secrets and variables → Actions.
  - Created the branch `lec08-gate-test`, deleted the citation line from `app/agent.py`, committed and pushed it, and opened a pull request from `lec08-gate-test` into `lec08` in my own fork.
  - After the check failed, I ran `git revert --no-edit HEAD` and `git push`, waited for the check to run again, and then closed the pull request without merging.
- Results:
  - Pull request #8 (`lec08-gate-test` into `lec08`, in my fork). The check "Quality gate / gate (pull_request)" ran automatically on each push.
  - Commit `855eb55` (citation line deleted): **red ✗**, "All checks have failed", failing after 55 seconds. Stage 0 passed, and Stage 1 used the repository secret and failed on the regression cases, so the job exited with code 1.
  - Commit `53ed6d9` (`git revert`, line restored): **green ✓**, "All checks have passed", successful in 25 seconds. After the revert, `app/agent.py` on the test branch was the same as on `lec08`.
  - I closed pull request #8 without merging. While the check was red, the "Merge pull request" button was still active, because no branch protection was set. This shows why a required status check is needed (see below).
- Notes or questions:
  - **Branch protection or a ruleset:** a check that fails only shows a red mark; it does not stop someone from clicking "Merge" by itself. With a ruleset on `lec08` and `main` that requires the status check `gate` to pass, plus "Require a pull request before merging", nobody can merge or push directly while the gate is red. "Block force pushes" also keeps the history that the gate checked.
  - **CODEOWNERS:** a file `.github/CODEOWNERS` with lines such as `/app/agent.py @sazzadhossain05`, `/app/gate.py @sazzadhossain05`, `/data/eval/ @sazzadhossain05` and `/.github/workflows/ @sazzadhossain05`, together with "Require review from Code Owners", means that a change to the instructions, the gate rules, the evaluation set or the workflow cannot be merged without review by the owner. This matters because a change could also weaken the gate itself, for example by deleting a rule or a regression case, and the gate cannot catch changes to its own rules.
  - The workflow runs Stage 1 only when the secret exists. For pull requests from forks, GitHub does not pass secrets, so Stage 1 would be skipped. Only Stage 0 protects those pull requests, and a reviewer has to know this.
