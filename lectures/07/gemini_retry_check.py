"""Lecture 07 Advanced 1 fix: offline check of the Gemini retry in simplechat/lambda/index.py.

No network, AWS or API key is used. boto3/botocore are replaced by stubs, urllib.request.urlopen
by a fake that answers with the HTTP codes listed in each case, and time.sleep only records the
wait. Run it while the Gemini version of index.py is in place (bash lec07.sh adv1-fix does this):

    python3 lectures/07/gemini_retry_check.py simplechat/lambda/index.py
"""

import email.message
import importlib.util
import io
import json
import sys
import types
import urllib.error

sys.dont_write_bytecode = True  # keep simplechat/lambda free of __pycache__
PATH = sys.argv[1] if len(sys.argv) > 1 else "simplechat/lambda/index.py"


class ClientError(Exception):
    pass


stubs = {name: types.ModuleType(name) for name in ("boto3", "botocore", "botocore.config", "botocore.exceptions")}
stubs["boto3"].client = lambda *args, **kwargs: None
stubs["botocore.config"].Config = lambda *args, **kwargs: None
stubs["botocore.exceptions"].ClientError = ClientError
sys.modules.update(stubs)

spec = importlib.util.spec_from_file_location("lambda_index", PATH)
index = importlib.util.module_from_spec(spec)
spec.loader.exec_module(index)
if not hasattr(index, "GEMINI_RETRY_CODES"):
    sys.exit("index.py has no Gemini retry; run this through: bash lec07.sh adv1-fix")
index.gemini_api_key = "test-key"  # skip Secrets Manager
index.MODEL_ID = "gemini-3.5-flash-lite"

OK = {"candidates": [{"content": {"parts": [{"text": "ok"}]}, "finishReason": "STOP"}],
      "usageMetadata": {"promptTokenCount": 5, "candidatesTokenCount": 1}}
BUSY = b'{"error": {"code": 503, "message": "The model is overloaded.", "status": "UNAVAILABLE"}}'
BAD = b'{"error": {"code": 400, "message": "Invalid JSON payload", "status": "INVALID_ARGUMENT"}}'
LIMIT_LONG = (b'{"error": {"code": 429, "status": "RESOURCE_EXHAUSTED", "details": [{"@type": '
              b'"type.googleapis.com/google.rpc.QuotaFailure", "violations": [{"quotaMetric": "'
              + b"x" * 400 + b'"}]}, {"@type": "type.googleapis.com/google.rpc.RetryInfo", "retryDelay": "40s"}]}}')
LIMIT = b'{"error": {"code": 429, "status": "RESOURCE_EXHAUSTED"}}'


def run(replies, history=None):
    """replies: list of (code, body, headers). Returns calls, waits, outcome and the last request."""
    calls, waits, sent = [], [], {}

    def fake_urlopen(request, timeout):
        calls.append(round(timeout, 1))
        sent["headers"] = {k.lower(): v for k, v in request.header_items()}
        sent["payload"] = json.loads(request.data)
        code, body, headers = replies[len(calls) - 1]
        if code == 200:
            return io.BytesIO(json.dumps(OK).encode())
        message = email.message.Message()
        for key, value in (headers or {}).items():
            message[key] = value
        raise urllib.error.HTTPError(request.full_url, code, "error", message, io.BytesIO(body))

    index.urllib.request.urlopen = fake_urlopen
    index.time.sleep = waits.append
    messages = (history or []) + [{"role": "user", "content": "hi"}]
    try:
        outcome = f"answer {index.call_gemini(messages)!r}"
    except urllib.error.HTTPError as error:
        outcome = f"HTTP {error.code} raised (the app returns 500)"
    return len(calls), [round(w, 1) for w in waits], outcome, sent


CASES = [
    # name, replies, expected calls, expected waits (min, max) per wait, expected outcome start
    ("503 once, then OK", [(503, BUSY, None), (200, b"", None)], 2, [(1.0, 1.3)], "answer"),
    ("503 twice, then OK", [(503, BUSY, None), (503, BUSY, None), (200, b"", None)], 3,
     [(1.0, 1.3), (2.0, 2.3)], "answer"),
    ("503 three times", [(503, BUSY, None)] * 3, 3, [(1.0, 1.3), (2.0, 2.3)], "HTTP 503"),
    ("400 (wrong request): no retry", [(400, BAD, None)], 1, [], "HTTP 400"),
    ("429 asking for 40 s: no retry", [(429, LIMIT_LONG, None)], 1, [], "HTTP 429"),
    ("429 with Retry-After: 1, then OK", [(429, LIMIT, {"Retry-After": "1"}), (200, b"", None)], 2,
     [(1.0, 1.0)], "answer"),
]

failed = 0
for name, replies, want_calls, want_waits, want_outcome in CASES:
    calls, waits, outcome, _ = run(replies)
    ok = (calls == want_calls and len(waits) == len(want_waits)
          and all(lo <= w <= hi for w, (lo, hi) in zip(waits, want_waits))
          and outcome.startswith(want_outcome))
    failed += not ok
    print(f"{'PASS' if ok else 'FAIL'}  {name:34s} calls={calls} waits={waits} -> {outcome}")

# The request format is still the Gemini one (roles, parts, generationConfig, key header)
_, _, _, sent = run([(200, b"", None)], history=[{"role": "user", "content": "Hi"},
                                                 {"role": "assistant", "content": "Hello!"}])
payload = sent["payload"]
fmt_ok = ([c["role"] for c in payload["contents"]] == ["user", "model", "user"]
          and payload["contents"][1]["parts"] == [{"text": "Hello!"}]
          and payload["generationConfig"]["maxOutputTokens"] == 512
          and "inferenceConfig" not in payload
          and sent["headers"].get("x-goog-api-key") == "test-key")
failed += not fmt_ok
print(f"{'PASS' if fmt_ok else 'FAIL'}  request format                     roles="
      f"{[c['role'] for c in payload['contents']]} maxOutputTokens={payload['generationConfig']['maxOutputTokens']}")
print(f"{len(CASES) + 1 - failed} of {len(CASES) + 1} checks passed")
sys.exit(1 if failed else 0)
