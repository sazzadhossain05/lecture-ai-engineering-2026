# Lecture 06 answers

All outputs are saved in [`runs/`](runs/). Each output file starts with the exact command that produced it. Model: `gemini-3.5-flash-lite`. One run per question unless a number of runs is given.

## Exercises

- Tool name in STEP 1 — `glossary_search_glossary` (`runs/step1_mcp_list_tools.txt`). For comparison, the Lecture 05 agent (`app.agent --list-tools`) shows `search_materials` with the same three parts: name, description and arguments (`runs/step1_agent_list_tools.txt`).
- STEP 2 [tool call] — `glossary_search_glossary({'query': 'levels'})`
- STEP 3 [tool call] — `fetch_fetch({'url': 'https://modelcontextprotocol.io/'})`
- STEP 4 [tool call] — `aws_aws___search_documentation({'search_phrase': 'Amazon S3 versioning overview'})`
- Observations and questions —

| Step | Servers in `app/mcp_servers.json` | Tools visible to the model | Input / output tokens | Model responses | Answer |
|---|---|---|---|---|---|
| STEP 2 | glossary | 1 | 624 / 152 | 2 | Correct: Basic, Implementation, Advanced; any one level completes the homework |
| STEP 3 | glossary, fetch | 2 | 2,142 / 191 | 2 | Correct three-line summary of the MCP introduction, in Japanese |
| STEP 4 | glossary, fetch, aws | 7 | 6,253 / 102 | 2 | Correct: versioning keeps every version of an object so it can be restored |

  - **Tool definitions cost tokens on every request.** After the AWS server was added (5 more tools), every question used about 5,600 to 5,800 input tokens, even when no AWS tool was called. For example, the Lecture 02 quiz in the homework used 5,666 input tokens, and its tool result was only one short glossary entry. With the glossary server alone, STEP 2 used 624. The questions differ, so this is not an exact measurement, but it matches the point in Part 3 that many tools crowd the context (tool search).
  - **The fetch server checked robots.txt.** Its log shows `GET /robots.txt`, then a 307 redirect to `/docs/2026-07-28/getting-started/intro.md`, and `robots.txt` again before reading the page. This is the default protection described in the exercise.
  - **An instruction caused a wrong label.** The agent instructions say "End your answer with the relevant lecture number". The fetch and AWS answers ended with "Lecture 1", although neither topic comes from Lecture 1.
  - STEP 4 sends my question to AWS. With an external server, I need to check what I send before using it with private data.
  - Question: when external servers add many tools that most questions do not need, is it better to keep them in a separate configuration, or to use tool search?

## Homework

- Level attempted (Basic / Implementation / Advanced) — **Advanced.** I also completed Basic and Implementation; each level is a separate commit.
- What you did — see each level below.
- Results — see each level below.
- Observations and questions — at the end of each level.

Tests: `uv run pytest -q` gives 21 passed at the starting point, 21 passed after Basic, and 30 passed after Implementation (9 new tests in `tests/test_lec06_homework.py`; no API key needed).

### Basic: publish `get_lecture_summary`

- **What I did:** added one line under the TODO in `app/mcp_server.py`: `server.tool()(tools.get_lecture_summary)`. `git status --short --untracked-files=no` showed only ` M app/mcp_server.py` (`runs/basic_git_status.txt`), so the agent side was not changed.
- **Results:**
  - `--list-tools` now shows `glossary_get_lecture_summary` with the argument `{"lecture": {"title": "Lecture", "type": "integer"}}` (8 tools in total, with fetch and aws).
  - "What do we learn in Lecture 2?" → `glossary_get_lecture_summary({'lecture': 2})`. The answer listed the Lecture 02 topics from `data/lectures/02.md` (pretraining compared with fine-tuning, SFT, PEFT and LoRA, quantization, overfitting). 5,782 / 304 tokens, 2 model responses.
  - Tests: 21 passed.
- **Observations:**
  - The agent instructions already said "Use get_lecture_summary when asked about the contents of a lecture" before this tool was published. The agent reads the list of tools from the server every time it starts, so one line on the server side was enough.
  - The answer wrote "QLORe & Quantization", but the summary file says "QLoRA". The tool result was correct; the mistake came from the model.

### Implementation: publish `make_quiz` with a clear message for an out-of-range lecture

- **What I did:**
  1. `app/tools.py`: added my `make_quiz` tool from Lecture 03. Before choosing a question, `pick_quiz()` checks the argument, with two cases:
     - A lecture outside the course (the course has Lectures 1 to 13): "`lecture=99 is out of range: the course has Lectures 1 to 13. Quizzes exist for Lectures 1, 2, 3, 4, 6. Do not guess another number; ask the learner which of these to use.`"
     - A course lecture with no glossary terms (5 and 7 to 13): "`lecture=5 is a course lecture, but the glossary has no terms for it yet, so no quiz can be made. Quizzes exist for Lectures 1, 2, 3, 4, 6. Ask the learner which of these to use.`"
     - Each message says which argument is wrong, which values are valid, and what to do, as in the slide "Errors should say which argument to fix and how". When `make_quiz` is called directly, it still returns the message as text, as in Lecture 03.
  2. `app/mcp_server.py`: published `make_quiz` with the same description. The description now gives the range: "lecture: the lecture number, an integer from 1 to 13". By default, an out-of-range lecture raises `ToolError`, so the result has `isError: true`, as the MCP specification recommends for input mistakes. To compare, the option `--quiz-errors` can switch to `return` (a normal result with the same text) or `exception` (a plain `ValueError`).
  3. `tools/lec06_error_paths.py`: starts the real server for each mode, lets a scripted model call `make_quiz(lecture=99)`, and prints exactly what the agent sends back to the model. No API key is needed.
  4. `tests/test_lec06_homework.py`: 9 tests. They check that the tools are published, that the summary and a valid quiz come back through MCP, and what the model receives for lectures 99, 0 and 5 in each mode.

- **Result 1: what reaches the model** (`runs/impl_error_paths.txt`, exact text):

| Mode | How the agent passes it to the model | Text the model receives |
|---|---|---|
| `tool-error` (default) | Retry prompt (`isError: true`), shown as `[tool error]` in the trace | "Error executing tool make_quiz: lecture=99 is out of range: … ask the learner which of these to use." followed by "Fix the errors and try again." |
| `return` | Normal tool result, shown as `[tool return]` | "lecture=99 is out of range: … ask the learner which of these to use." |
| `exception` | Retry prompt (`isError: true`) | Only "Error executing tool make_quiz" and "Fix the errors and try again." The SDK keeps the text of an unexpected exception on the server and only logs it there with a traceback. |

  When the scripted model repeats the same wrong call (`runs/impl_error_paths_repeat2.txt`), the `tool-error` and `exception` modes stop the whole run: "Tool 'glossary_make_quiz' exceeded max retries count of 1". The `return` mode keeps running.

- **Result 2: real model runs:**

| Question | Mode | Runs | Tool calls | Input tokens (each run) | Model responses | Answer |
|---|---|---|---|---|---|---|
| "Give me one review question from Lecture 02." | default | 1 | `make_quiz(2)` | 5,666 | 2 | Asked "What does Epoch mean?" and kept the answer hidden |
| "Create a quiz for Lecture 99." | all three | 9 (3 per mode) | `get_lecture_summary(99)` only, never `make_quiz` | 5,664 | 2 | Correct in all 9: Lecture 99 does not exist, available sessions 01, 02, 03, 04, 06 |
| "Create a quiz for Lecture 5." | `tool-error` | 1 | `make_quiz(5)` → `[tool error]` | 5,690 | 2 | Correct: no terms for Lecture 5; offered Lectures 1, 2, 3, 4, 6 |
| "Use the make_quiz tool to create a quiz for Lecture 99." | `tool-error` | 2 | `make_quiz(99)` → `[tool error]` | 5,708 | 2 | Correct in both: Lectures 1 to 13 exist, quizzes for 1, 2, 3, 4, 6; asked me to choose |
| same | `return` | 2 | `make_quiz(99)` → `[tool return]` | 5,695 | 2 | Correct in both, same content |
| same | `exception` | 2 | `make_quiz(99)` → `[tool error]` with no reason | 5,652 | 2 | Incomplete in both: took "1 to 13" from the tool description, did not list the lectures that have quizzes; one run ended with "(Lecture 0)", and the other stated as a fact that the glossary has no entry for Lecture 99, which it could not know |
| "Use the make_quiz tool to create a quiz for Lecture 5." | `tool-error` | 2 | `make_quiz(5)` → `[tool error]` | 5,704 | 2 | Correct in both |
| same | `return` | 2 | `make_quiz(5)` → `[tool return]` | 5,691 | 2 | Correct in both |
| same | `exception` | 2 | `make_quiz(5)` → `[tool error]`, then `get_lecture_summary(5)` | 8,570 | 3 | Correct in the end, but needed an extra tool call to find the reason: 50% more input tokens |

  One attempt (Lecture 99, `exception` mode, run 1) did not finish and was run again. Its output was not kept, so I do not know the cause.

- **Observations and questions:**
  - **The message text mattered more than how it was sent.** With my clear message, `tool-error` and `return` gave equally good answers in all 8 runs. With a plain exception, the model only saw "Error executing tool make_quiz". It then either answered with less information or spent an extra tool call and 50% more input tokens to find out why.
  - **The retry prompt did not make the model guess,** even though the agent library adds "Fix the errors and try again." In all runs it followed my sentence "ask the learner". But the library allows only one retry by default, so if a model repeats the same wrong call, the run stops with an error (shown with the scripted model). For a mistake that only the user can fix, like a lecture that does not exist, a normal result is the safer choice with this library. For a mistake the model can fix itself, like a wrong format, `isError: true` with a retry fits better.
  - **The model avoided the bad call when it was free to choose.** For "Create a quiz for Lecture 99" it checked `get_lecture_summary` first in all 9 runs and never called `make_quiz`. The tool description now says "an integer from 1 to 13", which may be the reason, but I did not run a version without that sentence, so I cannot confirm it. To test the error path, I had to name the tool in the question.
  - In the `return` mode the model received 13 fewer input tokens than in `tool-error` mode (5,695 compared with 5,708), because there is no "Error executing tool" prefix and no retry sentence.
  - Question: is it better to raise the agent's retry limit and keep `isError: true` for every input error, or to choose between an error and a normal result for each kind of mistake?

### Advanced: how VS Code configures MCP servers, compared with `app/mcp_servers.json`

- **Software:** VS Code. I use it every day, and GitHub Codespaces runs VS Code in the browser.
- **Documentation checked on 29 November 2026** (the pages say they were updated on 4 November 2026):
  - MCP configuration reference: https://code.visualstudio.com/docs/agents/reference/mcp-configuration
  - Add and manage MCP servers in VS Code: https://code.visualstudio.com/docs/agent-customization/mcp-servers
  - Manage MCP servers (trust, remote and Dev Containers): https://code.visualstudio.com/docs/agents/run/manage-mcp-servers
- **What I did:** read the three pages, compared them with the course file item by item, and wrote `.vscode/mcp.json`, which defines the same three servers in VS Code's format. I checked that it is valid JSON. I did not test it in VS Code's chat.
- **Results:**

| Item | `app/mcp_servers.json` (course) | VS Code |
|---|---|---|
| Where it is written | One file in the repository, read by `app.mcp_agent` every time it starts | Workspace: `.vscode/mcp.json` (VS Code format) or `.mcp.json` at the workspace root (portable format; offered when the experimental setting `chat.mcp.workspaceRootConfig.enabled` is on). User: `mcp.json` in the user profile (command "MCP: Open User Configuration") or `~/.copilot/mcp-config.json`. Command line: `code --add-mcp '{…}'` writes to the user profile. Dev Containers: `customizations.vscode.mcp` in `devcontainer.json` |
| Top-level key | `"mcpServers"` | `"servers"` in the VS Code format (with optional `"inputs"` and `"sandbox"`). The portable format uses `"mcpServers"`, like the course file |
| Server started by command | `"command"` and `"args"` (optional `"env"`). The agent decides the kind of server from the presence of `"command"` | `"type": "stdio"` (required), `"command"`, `"args"`, optional `"env"`, `"envFile"` and `"cwd"` (default: the workspace folder) |
| Server connected by URL | `"url"` only | `"type": "http"` or `"sse"` (required), `"url"`, optional `"headers"` and `"oauth"` |
| Secrets | Only plain values in `"env"` | `"inputs"` with `${input:id}`: VS Code asks once and stores the value securely; `"envFile"` loads variables from a file |
| Scope | This repository only | Workspace files: that project only. User profile and Copilot global file: all projects. In a remote window, such as Codespaces, paths and environment variables are resolved in the remote environment |
| Trust | None: every server in the file is started | Workspace servers follow Workspace Trust and cannot start in Restricted Mode. Other sources may ask before the first start. "MCP: Reset Trust" clears those decisions |
| Servers from other apps | Not supported | `chat.mcp.discovery.enabled` can read servers from Claude Desktop, Cursor, Windsurf and GitHub Copilot CLI (only Copilot CLI is on by default) |

  The same three servers in `.vscode/mcp.json`:

  ```json
  {
    "servers": {
      "glossary": { "type": "stdio", "command": "uv", "args": ["run", "python", "-m", "app.mcp_server"] },
      "fetch": { "type": "stdio", "command": "uvx", "args": ["mcp-server-fetch==2026.11.11", "--no-readability-js"] },
      "aws": { "type": "http", "url": "https://knowledge-mcp.global.api.aws" }
    }
  }
  ```

- **Observations and questions:**
  - Only two changes were needed: rename `"mcpServers"` to `"servers"`, and add `"type"` to each server. VS Code requires `"type"`, while the course agent decides from `"command"` or `"url"`. The rest (`command`, `args`, `url`) has the same meaning.
  - VS Code's portable `.mcp.json` uses `"mcpServers"`, the same key as the course file, so the course format is close to the format that several tools share.
  - The course file has no trust step and no safe way to enter secrets. VS Code adds both, which matters when a configuration file comes from someone else (the exercise supplement on checking servers before adding them).
  - In Codespaces, a server started by command runs inside the Codespace, so it needs `uv` and `uvx` there. These are the same conditions as STEP 1 to 3.
  - The pages I read do not say how VS Code names tools for the model. The course agent uses "server name + `_` + tool name" (for example `glossary_make_quiz`).
  - Question: the guided setup in VS Code now prefers the Copilot global file and the workspace-root `.mcp.json`. Will `.vscode/mcp.json` stay supported, or should projects move to `.mcp.json`?
