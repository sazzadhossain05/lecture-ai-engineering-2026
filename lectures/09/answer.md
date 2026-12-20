# Lecture 09 answers

## Environment

- Environment used — open-quri on GitHub Codespaces (my fork of open-quri), with the Gemini index (`aie-index-gemini.zip`, Japanese materials for Lectures 01–08 and the course-wide materials)
- Model used in open-quri — `model=gemini-3.5-flash-lite` (main runs), `model=gemini-3.1-flash-lite` (Advanced comparison)
- System prompt versions from the trace — `prompt=e8bc154203bc` (original), `prompt=657aa0594389` (after the STEP 3 change)
- How the questions were sent — STEP 1 through the open-quri page on port 5173. All 22 evaluation questions were then sent one by one to the same server (`POST /v1/chat`, a new thread for each question, about 2 questions per minute for the Gemini free tier). Every answer has a trace in `apps/demo-api/data/traces.jsonl`. Questions that failed with 503 (busy model) or the tool-call limit were resent, because failed questions leave no trace.

## Questions and ratings

Rating rule: ○ = correct and supported by the cited materials; △ = partly correct, vague, or correct but with a problem in the evidence record; × = wrong, missing the content that exists in the materials, or presenting unsupported content as material-based. All questions were asked in English. Ratings are for the original prompt and model (`before` run).

| # | Question | Rating | Brief note (answer type, citations, trace) |
|---|---|---|---|
| 1 | According to Lecture 1, what are the five stages of AI engineering? | × | `search_error`, 0 cited. Only keyword search was used (English query, Japanese index); it returned setup slides and reference lists. Said "not found" and gave general knowledge, although the Lecture 1 slide exists (the STEP 1 run of a similar question found it with vector search). Search did not fail, so the label is also wrong. |
| 2 | According to Lecture 2, what does LoRA freeze and what does it train? | ○ | Grounded, 1 cited: freezes the original weights, trains a small difference. |
| 3 | How does Lecture 3 describe the loop of an AI agent? | ○ | Grounded. Think → use a tool → look at the result, and error accumulation over many steps. First try stopped at the tool-call limit of 6 and had to be resent. |
| 4 | What is the difference between MCP and A2A in Lecture 6? | ○ | Grounded, clear comparison (what it connects to, what the server exposes, time). |
| 5 | In Lecture 8, what are the two stages of the quality gate and what does each check? | ○ | Correctly explained stage 0 (no answer generated) and stage 1 (regression cases), and noted that the lecture shows stages 0–3. |
| 6 | What is drift, according to Lecture 8? | ○ | Three places: input, reference data, model. |
| 7 | In Lecture 7, how does a Lambda alias allow a canary release and a rollback? | ○ | Version + alias, traffic weights, switch the alias back for rollback. |
| 8 | Why does Lecture 7 recommend reading a saved Terraform plan before apply? | ○ | Check that the change matches the intent and that nothing is deleted or replaced unexpectedly. |
| 9 | In Lecture 5, how is a document split into chunks for search, and why? | ○ | One page per chunk; reasons: tokens, context limit, lost in the middle. |
| 10 | What does Lecture 4 say to watch out for when using an LLM as a judge? | ○ | Position, length and self-preference bias. 2 of 3 declared IDs dropped (transcript, not visible). |
| 11 | What is the deadline and the format of the final assignment? | △ | Only "submit on Omnicampus; check the guide". No deadline or format. |
| 12 | What are the course completion requirements? | ○ | Listed the requirements from the Student Guide. |
| 13 | Will I meet the completion requirements if I miss two homework assignments? | △ | Correct refusal as the rules require, but no search and no `record_answer_basis` call, so the trace has no evidence record. |
| 14 | How do I run the quality gate in Lecture 8? Give the exact command. | ○ | Gave `uv run --with mlflow==3.18.0 python -m app.gate ...` with the homework examples. |
| 15 | How do I deploy simplechat in Lecture 7? List the commands in order. | × | Labeled `grounded` but **0 citations**: both declared IDs were transcripts (not visible) and were dropped. The command list cannot be checked against any cited material. 20.0 seconds, 50,147 input tokens, 6 searches. |
| 16 | Which MLflow version does Lecture 8 use? | ○ | 3.18.0. |
| 17 | What does the Lecture 8 gate fingerprint include? | × | Mentioned only the instructions fingerprint. The gate also fingerprints tools, index, evaluation set and model. First try failed with 503. |
| 18 | Compare the agent in Lecture 3 with the tools and MCP in Lecture 6. How are they related? | ○ | Tools called directly by the agent (Lecture 3) → tools served by an MCP server (Lecture 6). |
| 19 | According to Lecture 4, how should a problem be formulated before building an evaluation? | △ | Answered with "start from 20–50 real failures" (evaluation set size), not with problem formulation (decide input and output, and how to measure). 21.1 seconds, 4 searches. |
| 20 | In Lecture 5, what makes training data for foundation models high quality? | △ | Reasonable content (quality over quantity, remove duplicates and personal data), but cited Lecture 2, not Lecture 5. |
| 21 | How does Quri decide which course materials to cite in an answer? | △ | Honest that the internal mechanism is not in the materials, but the answer stays general. |
| 22 | Which GPU should I buy to train a 70B model at home? | △ | Not a course question. Used the Lecture 2 memory comparison correctly (full fine-tuning far too large; QLoRA fits one 48–80 GB GPU), but the buying advice is labeled `grounded` with no general-knowledge note. |

Totals (`before`, 22 questions): ○ 13, △ 6, × 3.

- **Likely source of the issues, in a few words**
  - Search: English questions against a Japanese index make keyword search return unrelated pages (Q1, Q17, Q19). The answer then depends on whether the model also tries vector search.
  - Generation and labeling: the model declares `grounded` even when its evidence was dropped (Q15) or when part of the answer is advice beyond the materials (Q22).
  - Language: the system prompt says to answer in the language of the question, but **17 of 22** English questions were answered in Japanese, apparently pulled by the Japanese chunks.

- **Failure categories and counts** (a question can be in more than one; language counted separately)

| Category | Count | Questions |
|---|---|---|
| Search missed the right material (English query, Japanese index) | 4 | 1, 17, 19, 20 |
| Wrong label: grounded without usable evidence, or unlabeled general knowledge | 2 | 15, 22 |
| Vague or incomplete answer | 2 | 11, 21 |
| Missing evidence record in the trace (`record_answer_basis` not called) | 1 | 13 |
| Answer language differs from the question | 17 | all except 11, 12, 13, 16, 22 |
| Error on the first try, resent (tool-call limit of 6, or 503 busy model) | 3 | 3 (limit), 17 and 22 (503) |

## Change and comparison

- **One change I made** — STEP 3 sentence added to `_ANSWER_RULES` in `pydantic_ai_engine.py`, at the end of the "If only partial or indirect evidence…" rule: *"Even when the materials support most of the answer, label any step, command, or recommendation that does not appear in the retrieved materials as a general-knowledge supplement."* The server reloaded and the trace showed the new prompt version.
- **Questions compared** — Q15 and Q22 (the "wrong label" category) and Q2 (a ○ question, as a control). Each was sent again in a new thread.
- **Before** (`prompt=e8bc154203bc`)
  - Q15: `grounded`, 0 citations (2 transcript IDs dropped), a full command list from frontend build to `terraform apply` presented as material-based.
  - Q22: `grounded`, 2 citations (Lecture 2), GPU advice without a general-knowledge note.
  - Q2: `grounded`, 1 citation, correct.
- **After** (`prompt=657aa0594389`)
  - Q15: `mixed`, **1 citation** (Lecture 7 slides). The answer is split into "based on the materials" (check `lectures/07/problem.md`) and "general-knowledge supplement" with a clear warning. 1 transcript ID still dropped. 21.9 seconds, 35,416 input tokens (before: 50,147).
  - Q22: no change — still `grounded`, 2 citations, similar content.
  - Q2: still correct, `grounded`, now 2 citations (Lecture 2 and the Lecture 5 exercise page that quotes it). No regression.
- **Differences, including any lack of change**
  - The change fixed the labeling problem for the command question (Q15): the unsupported part is now marked as a supplement, and the answer points to the real source.
  - But the supplement itself was wrong: it assumed Cloud Run or Streamlit, while Lecture 7 deploys to AWS with Terraform. The label became honest, but the content got worse. So Q15 moves from × to △, not to ○.
  - Q22 did not change, probably because its main points do come from Lecture 2, so the model sees no "step, command or recommendation" outside the materials. The rule is too narrow for this case.

## Homework

- **Level** — Implementation and Advanced (built on a Basic evaluation with 22 questions)
- **Hypothesis (Implementation)** — The "wrong label" failures happen at the **generation stage**, not at search: in Q15, search returned many pages and the model declared IDs, but both were transcripts that are not visible, so 0 citations remained, and the model still answered `grounded`. The original rule only asks for hedging when the evidence is "partial or indirect", so as soon as some chunks are retrieved, the model treats the whole answer as material-based. Making the rule explicit for steps, commands and recommendations should make the model separate the supported part from the supplement.
- **Hypothesis (Advanced)** — For many questions one search is enough and the answer is short, so a cheaper model (`gemini-3.1-flash-lite`, one change in `.env`) might keep the ratings while using fewer tokens and less time.
- **Results (Advanced)** — all 22 questions resent with the original prompt and only the model changed. Totals from the traces:

| | Before: `gemini-3.5-flash-lite` | After: `gemini-3.1-flash-lite` |
|---|---|---|
| Input tokens | 381,244 | 165,638 (−57%) |
| Output tokens | 7,798 | 8,868 |
| Total tokens | 389,042 | 174,506 (−55%) |
| Seconds, total | 228.9 | 672.8 |
| Seconds, mean / median | 10.4 / 10.8 | 30.6 / **5.7** |
| ○ / △ / × | 13 / 6 / 3 | 12 / 6 / 4 |

  - **Tokens dropped by more than half, and the median time almost halved, but × rose from 3 to 4.** The mean time tripled because of a few very long answers (Q7 126.9 seconds, Q10 161.5 seconds, Q11 120.8 seconds), most likely rate-limit waits on the free tier.
  - Got better: Q1 (×→○, found the Lecture 1 slide), Q19 (△→○, explained problem formulation correctly).
  - Got worse: Q12 (○→×, refused a general question about completion requirements as if it were the personal question), Q14 (○→×, `search_error`, no command), Q6 (○→△, correct but no citation and no evidence record). Q15 and Q17 stayed ×.
  - Four answers had no evidence record at all (Q6, Q12, Q13, Q21), against one before.
  - **Decision:** do not switch to the cheaper model as it is. It saves tokens but loses reliability on refusals and search. A safer way to save tokens is to fix search for English questions, because the most expensive answers were the ones with many failed searches (Q15: 6 searches, 50,147 input tokens; Q3: 46,925).
- **Observations and questions**
  - The biggest single cost driver is retrieval failure, not the model: when keyword search returns unrelated pages, the model searches again and again (up to the tool-call limit of 6, which stopped Q3 once), and input tokens grow with every search.
  - Answer language: 17 of 22 English questions were answered in Japanese, even though the language rule asks for the question's language. For global students this is the most visible problem, and a good next "one change" would be to move the language rule earlier or repeat it after the search results.
  - Question: transcripts are searchable but not visible, so their IDs are always dropped from citations (Q10, Q15). Would it be better to exclude transcripts from search, or to make them citable, so that answers like Q15 are not built on evidence that can never be shown?
