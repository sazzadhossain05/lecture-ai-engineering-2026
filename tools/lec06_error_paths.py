"""Lecture 06 homework (Implementation): what reaches the model when make_quiz gets an out-of-range lecture.

No API key is needed. A scripted model (pydantic_ai FunctionModel) plays the model's part:
it calls glossary_make_quiz with the given lecture, then records exactly what the agent sends back to it.
The glossary MCP server is started for real over stdio, once for each error mode of app/mcp_server.py.

Usage (from the repository root):
    uv run python tools/lec06_error_paths.py
    uv run python tools/lec06_error_paths.py --lecture 5 --repeat 3
"""

import argparse
import json
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from pydantic_ai.exceptions import UnexpectedModelBehavior  # noqa: E402
from pydantic_ai.messages import ModelRequest, ModelResponse, RetryPromptPart, TextPart, ToolCallPart, ToolReturnPart  # noqa: E402
from pydantic_ai.models.function import AgentInfo, FunctionModel  # noqa: E402

from app.mcp_agent import build_mcp_agent  # noqa: E402

TOOL = "glossary_make_quiz"
MODES = ("tool-error", "return", "exception")


def config_for(mode: str, folder: Path) -> Path:
    """A configuration with only the glossary server, started with the given error mode."""
    path = folder / f"mcp_{mode}.json"
    args = ["run", "python", "-m", "app.mcp_server", "--quiz-errors", mode]
    path.write_text(json.dumps({"mcpServers": {"glossary": {"command": "uv", "args": args}}}), encoding="utf-8")
    return path


def scripted_model(lecture: int, repeat: int, seen: list):
    """Call the tool `repeat` times with the same lecture, then answer. Record what comes back each time."""
    def respond(messages: list, info: AgentInfo) -> ModelResponse:
        last = messages[-1]
        if isinstance(last, ModelRequest):
            for part in last.parts:
                if isinstance(part, (ToolReturnPart, RetryPromptPart)) and part.tool_name == TOOL:
                    seen.append(part)
        calls = sum(1 for m in messages if isinstance(m, ModelResponse) for p in m.parts if isinstance(p, ToolCallPart))
        if calls < repeat:
            return ModelResponse(parts=[ToolCallPart(TOOL, {"lecture": lecture})])
        return ModelResponse(parts=[TextPart("(answer written from the tool result)")])
    return FunctionModel(respond)


def describe(part) -> dict:
    if isinstance(part, ToolReturnPart):
        return {"sent to the model as": "tool result (ToolReturnPart)", "text": str(part.content)}
    return {"sent to the model as": "retry prompt (RetryPromptPart)", "text": part.model_response()}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--lecture", type=int, default=99)
    parser.add_argument("--repeat", type=int, default=1, help="How many times the scripted model repeats the same call")
    args = parser.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        for mode in MODES:
            seen: list = []
            agent = build_mcp_agent(config_for(mode, Path(tmp)))
            print(f"=== mode: {mode} | make_quiz(lecture={args.lecture}) called {args.repeat} time(s)")
            try:
                agent.run_sync("Create a quiz.", model=scripted_model(args.lecture, args.repeat, seen))
                outcome = "the run finished normally"
            except UnexpectedModelBehavior as e:
                outcome = f"the run stopped: {e}"
            for i, part in enumerate(seen, 1):
                info = describe(part)
                print(f"--- call {i}: {info['sent to the model as']}")
                print(info["text"])
            print(f"--- outcome: {outcome}\n")


if __name__ == "__main__":
    main()
