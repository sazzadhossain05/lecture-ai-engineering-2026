"""Lecture 06 homework tests: tools published on the glossary MCP server (no LLM or API key used).

The glossary server is started for real over stdio. A scripted model (FunctionModel) makes one tool
call, and the test reads exactly what the agent sends back to the model.
"""

import json

import pytest
from pydantic_ai.messages import ModelRequest, ModelResponse, RetryPromptPart, TextPart, ToolCallPart, ToolReturnPart
from pydantic_ai.models.function import AgentInfo, FunctionModel
from pydantic_ai.models.test import TestModel

from app import tools
from app.mcp_agent import build_mcp_agent


def _glossary_config(tmp_path, *extra_args):
    """Only the glossary server, so external servers added in the exercise are not started."""
    args = ["run", "python", "-m", "app.mcp_server", *extra_args]
    path = tmp_path / "mcp_servers.json"
    path.write_text(json.dumps({"mcpServers": {"glossary": {"command": "uv", "args": args}}}), encoding="utf-8")
    return path


def _call_once(config, tool, arguments):
    """Call one tool once through MCP and return the part that the model receives back."""
    received = []

    def respond(messages: list, info: AgentInfo) -> ModelResponse:
        last = messages[-1]
        if isinstance(last, ModelRequest):
            received.extend(p for p in last.parts if isinstance(p, (ToolReturnPart, RetryPromptPart)))
        if received:
            return ModelResponse(parts=[TextPart("done")])
        return ModelResponse(parts=[ToolCallPart(tool, arguments)])

    build_mcp_agent(config).run_sync("test", model=FunctionModel(respond))
    assert len(received) == 1
    return received[0]


def test_basic_and_implementation_tools_are_published(tmp_path):
    model = TestModel(call_tools=[])
    build_mcp_agent(_glossary_config(tmp_path)).run_sync("Tool list", model=model)
    offered = {t.name: t for t in model.last_model_request_parameters.function_tools}
    assert {"glossary_search_glossary", "glossary_get_lecture_summary", "glossary_make_quiz"} <= set(offered)
    assert offered["glossary_make_quiz"].parameters_json_schema["properties"]["lecture"]["type"] == "integer"
    assert "1 to 13" in offered["glossary_make_quiz"].description


def test_lecture_summary_comes_back_through_mcp(tmp_path):
    part = _call_once(_glossary_config(tmp_path), "glossary_get_lecture_summary", {"lecture": 2})
    assert isinstance(part, ToolReturnPart)
    assert str(part.content).strip() == (tools.DATA_DIR / "lectures" / "02.md").read_text(encoding="utf-8").strip()


def test_valid_quiz_comes_back_as_a_tool_result(tmp_path):
    part = _call_once(_glossary_config(tmp_path), "glossary_make_quiz", {"lecture": 2})
    assert isinstance(part, ToolReturnPart)
    quiz = json.loads(str(part.content))
    assert quiz["lecture"] == 2 and quiz["question"].startswith("What does ")


@pytest.mark.parametrize(
    ("lecture", "expected"),
    [(99, "lecture=99 is out of range"), (0, "lecture=0 is out of range"), (5, "lecture=5 is a course lecture")],
)
def test_out_of_range_lecture_reaches_the_model_as_a_tool_error_with_the_fix(tmp_path, lecture, expected):
    part = _call_once(_glossary_config(tmp_path), "glossary_make_quiz", {"lecture": lecture})
    assert isinstance(part, RetryPromptPart)  # isError: true becomes a retry prompt in Pydantic AI
    text = part.model_response()
    assert expected in text
    assert "Quizzes exist for Lectures 1, 2, 3, 4, 6" in text


def test_return_mode_sends_the_same_text_as_a_normal_result(tmp_path):
    part = _call_once(_glossary_config(tmp_path, "--quiz-errors", "return"), "glossary_make_quiz", {"lecture": 99})
    assert isinstance(part, ToolReturnPart)
    assert str(part.content).startswith("lecture=99 is out of range")


def test_plain_exception_hides_the_message_from_the_model(tmp_path):
    part = _call_once(_glossary_config(tmp_path, "--quiz-errors", "exception"), "glossary_make_quiz", {"lecture": 99})
    assert isinstance(part, RetryPromptPart)
    text = part.model_response()
    assert "Error executing tool make_quiz" in text
    assert "out of range" not in text  # The SDK keeps the text of an unexpected exception on the server


def test_make_quiz_called_directly_still_returns_text():
    """The Lecture 03 behaviour is kept for agents that register the function directly."""
    assert json.loads(tools.make_quiz(3))["lecture"] == 3
    assert tools.make_quiz(99).startswith("lecture=99 is out of range")
    assert "no terms" in tools.make_quiz(5)
