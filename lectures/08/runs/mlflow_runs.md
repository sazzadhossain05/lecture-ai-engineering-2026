# MLflow runs (experiment lec08-gate)

Read back from the local MLflow tracking database. The 12-character values are the fingerprints the gate logs as parameters.

## Configuration

| # | Run | Start (UTC) | Gate | Stopped at | Model | Model version | Instructions | Tools | Index | Evaluation set | Repeat | Commit |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | step1-reference | 2026-12-14 03:51 | pass | stage1 | gemini-3.5-flash-lite | gemini-3.5-flash-lite | 28311a20723b | e67806e80b63 | 2cb6cb94c02c | 842df824d9ab | 1 | 5457dff |
| 2 | no-citations | 2026-12-14 03:52 | fail | stage1 | gemini-3.5-flash-lite | gemini-3.5-flash-lite | 189ff346c6ad | e67806e80b63 | 2cb6cb94c02c | 842df824d9ab | 1 | 5457dff (uncommitted changes) |
| 3 | restored | 2026-12-14 03:53 | fail | stage1 | gemini-3.5-flash-lite | gemini-3.5-flash-lite | 28311a20723b | e67806e80b63 | 2cb6cb94c02c | 842df824d9ab | 1 | 5457dff |
| 4 | backup-model | 2026-12-14 03:54 | fail | stage1 | gemini-3.1-flash-lite | gemini-3.1-flash-lite | 28311a20723b | e67806e80b63 | 2cb6cb94c02c | 842df824d9ab | 3 | 5457dff |
| 5 | main-model-3-rounds | 2026-12-14 03:56 | pass | stage1 | gemini-3.5-flash-lite | gemini-3.5-flash-lite | 28311a20723b | e67806e80b63 | 2cb6cb94c02c | 842df824d9ab | 3 | 5457dff |
| 6 | new-rule | 2026-12-14 03:57 | pass | stage1 | gemini-3.5-flash-lite | gemini-3.5-flash-lite | 28311a20723b | e67806e80b63 | 2cb6cb94c02c | 842df824d9ab | 1 | 95f5de1 |

## Measurements

| # | Run | Questions | Pass rate | Citation rate | Expected lecture rate | Cited pages rate | Search error rate | Model responses per question | Searches per question | Latency in seconds (mean / median / maximum) | Input tokens | Output tokens | Input tokens per question | Cost in US dollars |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | step1-reference | 3 | 1.00 | 1.00 | 1.00 | - | 0.00 | 2.33 | 1.33 | 3.2 / 3.4 / 4.0 | 10172 | 649 | 3391 | 0.0047 |
| 2 | no-citations | 3 | 0.00 | 0.00 | 0.00 | - | 0.00 | 2.00 | 1.00 | 2.3 / 2.3 / 2.5 | 6726 | 483 | 2242 | 0.0032 |
| 3 | restored | 3 | 0.67 | 0.67 | 0.67 | - | 0.00 | 2.33 | 1.33 | 2.7 / 2.1 / 3.8 | 9714 | 651 | 3238 | 0.0045 |
| 4 | backup-model | 9 | 0.78 ± 0.19 | 0.78 ± 0.19 | 0.78 | - | 0.00 | 2.00 | 1.00 | 5.7 / 4.9 / 12.6 | 20044 | 2039 | 2227 | 0.0081 |
| 5 | main-model-3-rounds | 9 | 1.00 ± 0.00 | 1.00 ± 0.00 | 1.00 | - | 0.00 | 2.33 | 1.33 | 2.7 / 2.3 / 4.2 | 30353 | 1969 | 3373 | 0.0140 |
| 6 | new-rule | 3 | 1.00 | 1.00 | 1.00 | 1.00 | 0.00 | 2.33 | 1.33 | 2.7 / 2.6 / 3.4 | 10023 | 557 | 3341 | 0.0044 |
