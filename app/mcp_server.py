"""Lecture 06 glossary and lecture summaries MCP server.

    uv run python -m app.mcp_agent --list-tools
    uv run python -m app.mcp_server --http

The first command lists tools without an API key. The second serves Streamable
HTTP at http://127.0.0.1:8000/mcp.

By default the server waits for input on stdio. MCP clients such as
app.mcp_agent launch it as a subprocess. If run directly, it will wait for input.
The functions registered in Lecture 03 are available through the same protocol
to the learning agent and to other MCP clients.
"""

import argparse
import json

from mcp.server.mcpserver import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

from app import tools

# Server name and description, shown to clients (distinct from the "glossary" key in the configuration file)
server = MCPServer(
    "aie2026-glossary",
    instructions="Provides the glossary and session key points for AIE2026 (AI Engineering Pilot Course).",
)

# Expose the same function as in Lecture 03 as an MCP tool. Its docstring and type hints become the description
server.tool()(tools.search_glossary)

# TODO(Basic homework): expose get_lecture_summary as well
server.tool()(tools.get_lecture_summary)

# Implementation homework: publish make_quiz from Lecture 03.
# How an out-of-range lecture is reported (for comparison; the default follows the MCP spec):
#   "tool-error" (default): a tool execution error (isError: true) whose text says which argument to fix and how
#   "return": a normal tool result containing the same text
#   "exception": a plain ValueError; the SDK hides its text and the model sees only "Error executing tool make_quiz"
QUIZ_ERROR_MODES = ("tool-error", "return", "exception")
QUIZ_ERRORS = "tool-error"  # Changed only by the --quiz-errors option of main()


def make_quiz(lecture: int) -> str:
    try:
        return json.dumps(tools.pick_quiz(lecture), ensure_ascii=False)
    except tools.QuizRequestError as e:
        if QUIZ_ERRORS == "return":
            return str(e)
        if QUIZ_ERRORS == "exception":
            raise ValueError(str(e)) from e
        raise ToolError(str(e)) from e


make_quiz.__doc__ = tools.make_quiz.__doc__  # The same description as in Lecture 03
server.tool()(make_quiz)


def main() -> None:
    parser = argparse.ArgumentParser(description="Glossary MCP server")
    parser.add_argument("--http", action="store_true", help="Start with Streamable HTTP (default: stdio)")
    parser.add_argument("--quiz-errors", choices=QUIZ_ERROR_MODES, default="tool-error",
                        help="How make_quiz reports an out-of-range lecture (default: tool-error)")
    args = parser.parse_args()
    global QUIZ_ERRORS
    QUIZ_ERRORS = args.quiz_errors
    if args.http:
        print("Starting the MCP server at http://127.0.0.1:8000/mcp (Ctrl+C to stop)")
        server.run(transport="streamable-http")
    else:
        # With stdio, standard output carries protocol messages, so do not print to it
        server.run()


if __name__ == "__main__":
    main()
