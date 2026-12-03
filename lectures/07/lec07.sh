#!/usr/bin/env bash
# Lecture 07 helper: exercise and homework steps, run one stage at a time.
#
#   bash lec07.sh check      STEP 1  sign-in check and Bedrock test
#   bash lec07.sh plan       STEP 2-3 state bucket, frontend build, terraform.tfvars, saved plan
#   bash lec07.sh apply      STEP 4  apply the saved plan (asks for "yes")
#   (sign in at the app URL in your browser and ask one question)
#   bash lec07.sh verify     STEP 5 + Basic  401 check, logs, access scope, state list, cost data
#   bash lec07.sh impl       Implementation  change, redeploy, compare, roll back (asks for "yes")
#   bash lec07.sh adv1       Advanced 1      Gemini API, then restore Bedrock (asks for "yes")
#   bash lec07.sh adv1-fix   Advanced 1 fix  retry for Gemini 503/429, 10 calls, restore Bedrock (asks for "yes")
#   bash lec07.sh adv2       Advanced 2-1    Blue/Green with a Lambda alias (asks for "yes")
#   bash lec07.sh prep22     Advanced 2-2    reset the model to Nova Lite before the AI part
#   bash lec07.sh canary22   Advanced 2-2    measure the canary (the AI may also run this)
#   bash lec07.sh status     where things stand (git and terraform)
#   bash lec07.sh cleanup    destroy everything when you are done with AWS (asks for "yes")
#
# Saved outputs go to lectures/07/runs/ with account IDs, emails, URLs and pool IDs removed.
# Nothing is applied to AWS unless you type "yes" after reading the plan summary.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
ROOT=$(pwd)
OUT=$ROOT/lectures/07/runs
TF=$ROOT/simplechat/terraform
export AWS_PROFILE=${AWS_PROFILE:-lecture-practical-ai-engineering}
export AWS_REGION=${AWS_REGION:-us-east-1}
export CHECKPOINT_DISABLE=1
QUESTION="What is Amazon S3 versioning, and why is it useful?"
mkdir -p "$OUT"

redact() {
  sed -E \
    -e 's/[0-9]{12}/<ACCOUNT_ID>/g' \
    -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/<EMAIL>/g' \
    -e 's#https://[a-z0-9]+\.execute-api\.#https://<API_ID>.execute-api.#g' \
    -e 's#[a-z0-9]+\.cloudfront\.net#<CLOUDFRONT_DOMAIN>.cloudfront.net#g' \
    -e 's/us-east-1_[A-Za-z0-9]+/us-east-1_<POOL_ID>/g' \
    -e 's/(user_pool_client_id[^"]*")[a-z0-9]{20,}/\1<CLIENT_ID>/g' \
    -e 's/(simplechat-web-)[a-z0-9]+/\1<SUFFIX>/g' \
    -e "s/${L7_API_ID:-__no_api_id__}/<API_ID>/g"
}
api_id() {  # the REST API id (it is part of the API URL, so saved files hide it)
  ( cd "$TF" && terraform output -raw api_gateway_url 2>/dev/null ) | sed -nE 's#https://([a-z0-9]+)\.execute-api.*#\1#p'
}
save() { redact > "$OUT/$1.txt"; echo "      saved lectures/07/runs/$1.txt"; }   # usage: command | save NAME
say() { echo; echo "== $*"; }
stop() { echo; echo "STOPPED: $*"; exit 1; }

need_login() {
  aws sts get-caller-identity --query Arn --output text 2>/dev/null | grep -q 'AWSReservedSSO_Student_' && return 0
  stop "AWS sign-in is missing or expired. Run:
  aws sso login --use-device-code --profile lecture-practical-ai-engineering
then run this command again."
}

confirm() {  # confirm "what will happen"
  echo
  echo ">>> $1"
  read -r -p ">>> Read the summary above. Type yes to apply, anything else to stop: " answer
  [ "$answer" = "yes" ] || stop "nothing was applied."
}

tfvar() {  # tfvar KEY VALUE   (VALUE written as-is: quote strings yourself)
  python3 - "$TF/terraform.tfvars" "$1" "$2" <<'PY'
import re, sys
path, key, value = sys.argv[1:]
text = open(path, encoding="utf-8").read()
line = f"{key} = {value}"
pattern = re.compile(rf"^\s*{re.escape(key)}\s*=.*$", re.M)
text = pattern.sub(line, text, count=1) if pattern.search(text) else text.rstrip("\n") + "\n" + line + "\n"
open(path, "w", encoding="utf-8").write(text)
PY
  ( cd "$TF" && terraform fmt terraform.tfvars >/dev/null 2>&1 )
}

plan_and_show() {  # plan_and_show NAME : saves the plan file, the redacted text and a summary
  local name=$1
  ( cd "$TF" && terraform validate -no-color >/dev/null ) || stop "terraform validate failed (see above)."
  ( cd "$TF" && terraform plan -no-color -out=day7.tfplan ) > /tmp/l7_plan.txt 2>&1 || { cat /tmp/l7_plan.txt; stop "terraform plan failed."; }
  ( cd "$TF" && terraform show -no-color day7.tfplan ) | save "${name}_plan"
  grep -E '^(Plan:|No changes)' /tmp/l7_plan.txt | tee /tmp/l7_planline.txt
  ( cd "$TF" && terraform show -json day7.tfplan ) | python3 -c '
import json, sys
from collections import Counter
plan = json.load(sys.stdin)
rows = []
for r in plan.get("resource_changes", []):
    a = r["change"]["actions"]
    if a in (["no-op"], ["read"]):
        continue
    act = "replace" if set(a) == {"create", "delete"} else a[0]
    rows.append((act, r["address"]))
for act, addr in rows:
    print(f"   {act:8s} {addr}")
c = Counter(a for a, _ in rows)
print("   resources replaced:", c["replace"], "| deleted:", c["delete"])
' | tee "$OUT/${name}_summary.txt"
  cat /tmp/l7_planline.txt >> "$OUT/${name}_summary.txt"
}

apply_saved() {  # apply_saved NAME
  ( cd "$TF" && terraform apply -no-color day7.tfplan ) > /tmp/l7_apply.txt 2>&1
  local rc=$?
  redact < /tmp/l7_apply.txt > "$OUT/$1_apply.txt"
  grep -E '^Apply complete|^Error' /tmp/l7_apply.txt | redact
  [ $rc -eq 0 ] || stop "apply failed; see lectures/07/runs/$1_apply.txt"
}

invoke() {  # invoke QUALIFIER MESSAGE  -> prints one summary line (and appends details to /tmp/l7_answers.txt)
  local fn target payload
  fn=$(cd "$TF" && terraform output -raw chat_lambda_function_name)
  target=$fn; [ -n "$1" ] && target="$fn:$1"
  payload=$(python3 -c 'import json,sys; print(json.dumps({"body": json.dumps({"message": sys.argv[1], "conversationHistory": []})}))' "$2")
  aws lambda invoke --function-name "$target" --cli-binary-format raw-in-base64-out \
    --payload "$payload" --log-type Tail /tmp/l7_resp.json > /tmp/l7_meta.json 2>/tmp/l7_err.txt \
    || { echo "invoke-error $(head -c 200 /tmp/l7_err.txt | redact)"; return 0; }
  python3 - <<'PY'
import base64, json, re
meta = json.load(open("/tmp/l7_meta.json"))
resp = json.load(open("/tmp/l7_resp.json"))
log = base64.b64decode(meta.get("LogResult", "")).decode("utf-8", "replace")
def find(p, default="-"):
    m = re.search(p, log)
    return m.group(1) if m else default
status = resp.get("statusCode", "?")
try:
    body = json.loads(resp.get("body") or "{}")
except Exception:
    body = {}
answer = (body.get("response") or body.get("error") or "").replace("\n", " ")
model = find(r"Using model: (\S+)")
tin = find(r'"inputTokens": (\d+)', find(r'"promptTokenCount": (\d+)'))
tout = find(r'"outputTokens": (\d+)', find(r'"candidatesTokenCount": (\d+)'))
stop = find(r'"stopReason": "(\w+)"', find(r'"finishReason": "(\w+)"'))
dur = find(r"REPORT RequestId: \S+\s+Duration: ([\d.]+) ms")
init = find(r"Init Duration: ([\d.]+) ms", "")
line = (f"version={meta.get('ExecutedVersion','?')} status={status} model={model} in={tin} out={tout} "
        f"stop={stop} duration_ms={dur}" + (f" init_ms={init}" if init else ""))
print(line)
with open("/tmp/l7_answers.txt", "a", encoding="utf-8") as f:
    f.write(line + "\n   answer: " + answer[:600] + "\n")
err = find(r"(Error: .*)", "")
if err:
    with open("/tmp/l7_answers.txt", "a", encoding="utf-8") as f:
        f.write("   log: " + err[:300] + "\n")
PY
}

ask_same() {  # ask_same NAME TIMES [QUALIFIER] : same question several times, saved
  : > /tmp/l7_answers.txt
  for i in $(seq 1 "$2"); do invoke "${3:-}" "$QUESTION"; sleep 2; done
  { echo "Question: $QUESTION"; echo; cat /tmp/l7_answers.txt; } | save "$1"
}

commit_push() {  # commit_push MESSAGE [paths...]
  local msg=$1; shift
  git add "$OUT" "$@" 2>/dev/null
  git commit -q -m "$msg" 2>/dev/null && echo "      committed: $msg"
  # --no-verify: the old Git LFS hook needs git-lfs, which this container lacks; the course repository has no LFS files
  git push --no-verify -q -u origin lec07 2>/tmp/l7_push.txt && echo "      pushed to your fork (branch lec07)" \
    || { echo "      push failed:"; tail -3 /tmp/l7_push.txt; }
}

gemini_code_edit() {  # Advanced 1: Gemini generateContent in index.py, one secret in lambda.tf
  python3 - simplechat/lambda/index.py simplechat/terraform/lambda.tf <<'PY'
import sys
py, tf = sys.argv[1:]
s = open(py, encoding="utf-8").read()
if "def call_gemini" not in s:
    s = s.replace("import re  # 正規表現モジュールをインポート\n",
                  "import re  # 正規表現モジュールをインポート\nimport urllib.error\nimport urllib.request\n", 1)
    anchor = "# 1 回のリクエストで受け付ける量の上限"
    gemini = '''# ------------------------------------------------------------
# Lecture 07 Advanced 1: call the Gemini API (generateContent) instead of Bedrock
# when MODEL_ID starts with "gemini". The API key is read from Secrets Manager.
# ------------------------------------------------------------
GEMINI_SECRET_ARN = os.environ.get("GEMINI_SECRET_ARN", "")
GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
gemini_api_key = None  # cached while this Lambda instance is warm, like the Bedrock client


def get_gemini_api_key():
    global gemini_api_key
    if gemini_api_key is None:
        secrets = boto3.client("secretsmanager", region_name=bedrock_region)
        gemini_api_key = secrets.get_secret_value(SecretId=GEMINI_SECRET_ARN)["SecretString"].strip()
    return gemini_api_key


def to_gemini_request(messages, max_tokens=512, temperature=0.7, top_p=0.9):
    # The app keeps "user"/"assistant" and plain text. Gemini needs "user"/"model",
    # text inside "parts", and "generationConfig" with "maxOutputTokens".
    contents = [{"role": "model" if m["role"] == "assistant" else "user",
                 "parts": [{"text": m["content"]}]} for m in messages]
    return {"contents": contents,
            "generationConfig": {"maxOutputTokens": max_tokens, "temperature": temperature, "topP": top_p}}


def call_gemini(messages):
    request = urllib.request.Request(
        GEMINI_URL.format(model=MODEL_ID),
        data=json.dumps(to_gemini_request(messages)).encode("utf-8"),
        headers={"Content-Type": "application/json", "x-goog-api-key": get_gemini_api_key()},
        method="POST")
    try:
        with urllib.request.urlopen(request, timeout=25) as response:  # below API Gateway's 29 s limit
            result = json.loads(response.read())
    except urllib.error.HTTPError as error:
        print("Gemini HTTP error:", error.code, error.read().decode("utf-8", "replace")[:500])
        raise
    candidate = (result.get("candidates") or [{}])[0]
    print("Gemini response:", json.dumps({"finishReason": candidate.get("finishReason"),
                                          "usageMetadata": result.get("usageMetadata")}, ensure_ascii=False))
    text = "".join(p.get("text", "") for p in candidate.get("content", {}).get("parts", []))
    if not text:
        raise Exception("No response content from Gemini")
    return text


'''
    assert anchor in s
    s = s.replace(anchor, gemini + anchor, 1)
    start = s.index("        # invoke_model用のリクエストペイロード")
    end_marker = "        assistant_response = response_body['output']['message']['content'][0]['text']\n"
    end = s.index(end_marker) + len(end_marker)
    block = s[start:end]
    indented = "".join(("    " + line) if line.strip() else line for line in block.splitlines(True))
    s = (s[:start] + '        if MODEL_ID.startswith("gemini"):\n'
         '            assistant_response = call_gemini(messages)\n'
         '        else:\n' + indented + s[end:])
    open(py, "w", encoding="utf-8").write(s)
t = open(tf, encoding="utf-8").read()
if "gemini" not in t:
    policy_anchor = "# ロググループを Terraform で管理し"
    t = t.replace(policy_anchor, '''# Lecture 07 Advanced 1: read only the Gemini API key secret (created with the AWS CLI,
# so the key never enters Terraform state)
data "aws_secretsmanager_secret" "gemini" {
  name = "simplechat/gemini-api-key"
}

data "aws_iam_policy_document" "chat_lambda_gemini_secret" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [data.aws_secretsmanager_secret.gemini.arn]
  }
}

resource "aws_iam_role_policy" "chat_lambda_gemini_secret" {
  name   = "gemini-secret-read"
  role   = aws_iam_role.chat_lambda.id
  policy = data.aws_iam_policy_document.chat_lambda_gemini_secret.json
}

''' + policy_anchor, 1)
    t = t.replace("      SHARED_BEDROCK_ROLE_ARN = var.shared_bedrock_role_arn\n",
                  "      SHARED_BEDROCK_ROLE_ARN = var.shared_bedrock_role_arn\n"
                  "      GEMINI_SECRET_ARN       = data.aws_secretsmanager_secret.gemini.arn\n", 1)
    t = t.replace("    aws_iam_role_policy.chat_lambda_bedrock,\n",
                  "    aws_iam_role_policy.chat_lambda_bedrock,\n    aws_iam_role_policy.chat_lambda_gemini_secret,\n", 1)
    open(tf, "w", encoding="utf-8").write(t)
print("      code changed")
PY
}

gemini_retry_edit() {  # replace call_gemini with a version that retries short Gemini outages
  python3 - simplechat/lambda/index.py <<'PY'
import sys
py = sys.argv[1]
s = open(py, encoding="utf-8").read()
if "GEMINI_RETRY_CODES" in s:
    print("      retry already added")
    sys.exit(0)
s = s.replace("import urllib.error\nimport urllib.request\n",
              "import random\nimport time\nimport urllib.error\nimport urllib.request\n", 1)
start = s.index("def call_gemini(messages):\n")
end = s.index("    candidate = (result.get(\"candidates\") or [{}])[0]\n")
retry = '''# Lecture 07 Advanced 1 fix: Gemini sometimes answers 503 (model busy) or 429 (rate limit) for a
# short time; 1 of 3 calls failed with "HTTP Error 503: Service Unavailable" in the first test.
# Retry those codes a few times with a growing wait, but finish in time: API Gateway stops
# waiting after 29 s and the Lambda timeout is 30 s.
GEMINI_RETRY_CODES = (429, 500, 503, 504)
GEMINI_MAX_ATTEMPTS = 3
GEMINI_TIME_BUDGET_S = 22.0


def gemini_wait_seconds(error, body, attempt):
    # Use the wait the server asks for (Retry-After header, or retryDelay in a 429 body);
    # otherwise wait about 1 s, then 2 s, with a little random jitter so retries do not line up.
    retry_after = error.headers.get("Retry-After") if error.headers else None
    if retry_after and retry_after.strip().isdigit():
        return float(retry_after)
    match = re.search(r'"retryDelay":\\s*"(\\d+(?:\\.\\d+)?)s"', body)
    if match:
        return float(match.group(1))
    return 2 ** (attempt - 1) + random.uniform(0, 0.3)


def call_gemini(messages):
    payload = json.dumps(to_gemini_request(messages)).encode("utf-8")
    deadline = time.monotonic() + GEMINI_TIME_BUDGET_S
    for attempt in range(1, GEMINI_MAX_ATTEMPTS + 1):
        request = urllib.request.Request(
            GEMINI_URL.format(model=MODEL_ID),
            data=payload,
            headers={"Content-Type": "application/json", "x-goog-api-key": get_gemini_api_key()},
            method="POST")
        try:
            remaining = deadline - time.monotonic()
            with urllib.request.urlopen(request, timeout=max(1.0, remaining)) as response:
                result = json.loads(response.read())
            break
        except urllib.error.HTTPError as error:
            # One log line per failure (the key is only in the request header, never in the body)
            body = error.read().decode("utf-8", "replace")
            print(f"Gemini HTTP error: {error.code} (attempt {attempt}/{GEMINI_MAX_ATTEMPTS})",
                  " ".join(body.split())[:300])
            wait = gemini_wait_seconds(error, body, attempt)
            if (error.code not in GEMINI_RETRY_CODES or attempt == GEMINI_MAX_ATTEMPTS
                    or time.monotonic() + wait >= deadline):
                raise
            print(f"Gemini retry: waiting {wait:.1f} s before attempt {attempt + 1}")
            time.sleep(wait)
    if attempt > 1:
        print(f"Gemini recovered on attempt {attempt}")
'''
s = s[:start] + retry + s[end:]
open(py, "w", encoding="utf-8").write(s)
print("      retry added")
PY
}

write_retry_check() {  # the offline check of the retry, kept in the repository as evidence
  cat > lectures/07/gemini_retry_check.py <<'PY'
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
PY
}

[ "$(git branch --show-current)" = "lec07" ] || stop "please run: git switch lec07"
command -v terraform >/dev/null || stop "Terraform is missing. Run Codespaces: Rebuild Container."

case "${1:-}" in

check)
  need_login
  say "STEP 1: role and Bedrock"
  aws sts get-caller-identity --query Arn --output text | grep -o 'AWSReservedSSO_Student_' | head -1 | sed 's/^/role check: /' | save step1_role
  aws bedrock-runtime converse --model-id us.amazon.nova-lite-v1:0 \
    --messages '[{"role":"user","content":[{"text":"Hello"}]}]' \
    --query 'output.message.content[0].text' --output text 2>&1 | save step1_bedrock
  cat "$OUT/step1_bedrock.txt"
  ;;

plan)
  need_login
  say "STEP 2: state bucket"
  ./simplechat/scripts/setup-state-bucket.sh 2>&1 | save step2_state_bucket
  say "STEP 2: build the frontend"
  ( cd simplechat/frontend && npm ci --no-audit --no-fund && npm run build ) > /tmp/l7_build.txt 2>&1 || { tail -20 /tmp/l7_build.txt; stop "frontend build failed."; }
  tail -5 /tmp/l7_build.txt | save step2_build
  say "STEP 3: terraform.tfvars (ignored by Git)"
  if [ ! -f "$TF/terraform.tfvars" ]; then
    cp "$TF/terraform.tfvars.example" "$TF/terraform.tfvars"
    read -r -p "Your email for signing in to the app (stays only in terraform.tfvars): " EMAIL
    [ -n "$EMAIL" ] || stop "no email given."
    ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
    tfvar allowed_account_ids "[\"$ACCOUNT\"]"
    tfvar allowed_emails "[\"$EMAIL\"]"
    echo "      terraform.tfvars created with your account ID and email"
  else
    echo "      terraform.tfvars already exists; keeping it"
  fi
  say "STEP 3: init, fmt, validate, plan"
  ( cd "$TF" && terraform init -no-color -input=false -backend-config=backend.hcl ) 2>&1 | tail -3 | save step3_init
  ( cd "$TF" && terraform fmt -check && echo "fmt: OK" ) 2>&1 | save step3_fmt
  ( cd "$TF" && terraform validate -no-color ) 2>&1 | save step3_validate
  plan_and_show step3
  ( cd "$TF" && terraform show -no-color day7.tfplan ) | redact | awk '/# aws_lambda_function.chat will be created/{p=1} p{print} p&&/^    }$/{exit}' > "$OUT/step3_lambda_block.txt"
  echo "      saved lectures/07/runs/step3_lambda_block.txt"
  echo
  echo "Now read lectures/07/runs/step3_plan.txt (or scroll up): check the account, the Lambda block,"
  echo "and that bedrock-invoke allows InvokeModel, InvokeModelWithResponseStream and sts:AssumeRole."
  echo "Then run: bash lec07.sh apply"
  ;;

apply)
  need_login
  [ -f "$TF/day7.tfplan" ] || stop "no saved plan. Run: bash lec07.sh plan"
  say "STEP 4: the saved plan"
  cat "$OUT/step3_summary.txt"
  confirm "Apply this plan to your AWS account (about 36 new resources)?"
  apply_saved step4
  ( cd "$TF" && terraform output -no-color ) | save step4_outputs
  echo
  echo "CloudFront takes 3-5 minutes. Your app address (keep it private):"
  ( cd "$TF" && terraform output -raw cloudfront_url ); echo
  echo "Find the email 'simplechat: temporary password', sign in, set a new password,"
  echo "ask this question in the app:  $QUESTION"
  echo "Then run: bash lec07.sh verify"
  commit_push "Lecture 07 exercise: STEP 1-4 outputs (redacted)"
  ;;

verify)
  need_login
  FN=$(cd "$TF" && terraform output -raw chat_lambda_function_name)
  say "STEP 5: API call without sign-in"
  curl -s -i -X POST "$(cd "$TF" && terraform output -raw chat_api_endpoint)" \
    -H 'Content-Type: application/json' -d '{"message":"hello","conversationHistory":[]}' | head -12 | save step5_curl_unauthenticated
  head -1 "$OUT/step5_curl_unauthenticated.txt"
  say "STEP 5: Lambda logs from your browser question (last 60 minutes)"
  aws logs tail "/aws/lambda/$FN" --since 60m --format short \
    --filter-pattern '?"Using model" ?"Bedrock response" ?REPORT ?Switching' 2>&1 | save step5_logs
  grep -c 'Using model' "$OUT/step5_logs.txt" | sed 's/^/      calls found in logs: /'
  say "Basic: who can do what"
  POOL=$(cd "$TF" && terraform output -raw user_pool_id)
  {
    echo "Admin-only user creation (sign-up disabled):"
    aws cognito-idp describe-user-pool --user-pool-id "$POOL" --query 'UserPool.AdminCreateUserConfig.AllowAdminCreateUserOnly' --output text
    echo "Users in the pool:"
    aws cognito-idp list-users --user-pool-id "$POOL" --query 'length(Users)' --output text
    echo "API Gateway authorizer type on POST /chat:"
    API=$(cd "$TF" && terraform output -raw api_gateway_url | sed -E 's#https://([^.]+)\..*#\1#')
    aws apigateway get-authorizers --rest-api-id "$API" --query 'items[].type' --output text
    echo "Website bucket public access block:"
    aws s3api get-public-access-block --bucket "$(cd "$TF" && terraform output -raw website_bucket_name)" --query 'PublicAccessBlockConfiguration' --output json
    echo "Page without sign-in (HTTP status of the app URL):"
    curl -s -o /dev/null -w '%{http_code}\n' "$(cd "$TF" && terraform output -raw cloudfront_url)"
    echo "Direct S3 object request (HTTP status):"
    curl -s -o /dev/null -w '%{http_code}\n' "https://$(cd "$TF" && terraform output -raw website_bucket_name).s3.amazonaws.com/index.html"
  } 2>&1 | save basic_access
  cat "$OUT/basic_access.txt"
  say "Basic: resources in the state"
  ( cd "$TF" && terraform state list ) | save basic_state_list
  wc -l < "$OUT/basic_state_list.txt" | sed 's/^/      resources: /'
  say "Basic: the same question 3 times, for token counts (cost estimate)"
  ask_same basic_same_question 3
  cat /tmp/l7_answers.txt | grep version=
  ( cd "$TF" && terraform output -raw model_id ) | save basic_model_id
  commit_push "Lecture 07 Basic: verification, access scope, state list, token counts (redacted)"
  echo; echo "Next: bash lec07.sh impl"
  ;;

impl)
  need_login
  say "Implementation: before (current version, same question 3 times)"
  ask_same impl_before 3
  grep version= /tmp/l7_answers.txt
  say "Implementation: change one thing (a system prompt for shorter answers)"
  python3 - simplechat/lambda/index.py <<'PY'
import sys
p = sys.argv[1]; s = open(p, encoding="utf-8").read()
old = '        request_payload = {\n            "messages": bedrock_messages,\n'
new = ('        request_payload = {\n'
       '            "system": [{"text": "Answer in at most three short sentences."}],  # Lecture 07 Implementation\n'
       '            "messages": bedrock_messages,\n')
if new in s:
    print("      already changed")
else:
    assert old in s, "index.py is not the expected version"
    open(p, "w", encoding="utf-8").write(s.replace(old, new, 1))
PY
  git diff simplechat/lambda/index.py | save impl_diff
  plan_and_show impl_change
  confirm "Deploy the changed Lambda code (expect: 0 to add, 1 to change, 0 to destroy)?"
  apply_saved impl_change
  sleep 5
  say "Implementation: after (same question 3 times)"
  ask_same impl_after 3
  grep version= /tmp/l7_answers.txt
  say "Implementation: roll back"
  git restore simplechat/lambda/index.py
  git status --short simplechat | save impl_rollback_git_status
  plan_and_show impl_rollback
  confirm "Deploy the original code again (rollback)?"
  apply_saved impl_rollback
  sleep 5
  : > /tmp/l7_answers.txt; invoke "" "$QUESTION"
  { echo "Question: $QUESTION"; cat /tmp/l7_answers.txt; } | save impl_after_rollback
  ( cd "$TF" && terraform plan -no-color -detailed-exitcode ) > /tmp/l7_check.txt 2>&1; echo "exit=$?" >> /tmp/l7_check.txt
  grep -E 'No changes|Plan:|exit=' /tmp/l7_check.txt | save impl_final_check
  cat "$OUT/impl_final_check.txt"
  commit_push "Lecture 07 Implementation: system prompt change, before/after, rollback (redacted)"
  echo; echo "Next: bash lec07.sh adv1"
  ;;

adv1)
  need_login
  [ -n "${GEMINI_API_KEY:-}" ] || stop "GEMINI_API_KEY is not set in this Codespace."
  GURL="https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent"
  say "Advanced 1: one minimal request to Gemini from Codespaces"
  curl -s "$GURL" -H "x-goog-api-key: $GEMINI_API_KEY" -H "Content-Type: application/json" \
    -d '{"contents":[{"role":"user","parts":[{"text":"Tell me the story of Momotaro in three lines."}]}]}' \
    | python3 -c 'import json,sys; r=json.load(sys.stdin); c=(r.get("candidates") or [{}])[0]; print(json.dumps({"text": "".join(p.get("text","") for p in c.get("content",{}).get("parts",[])), "finishReason": c.get("finishReason"), "usageMetadata": r.get("usageMetadata"), "error": r.get("error")}, ensure_ascii=False, indent=1))' \
    | save adv1_curl_ok
  cat "$OUT/adv1_curl_ok.txt"
  say "Advanced 1: what fails if the Bedrock format is sent unchanged (no deployment needed)"
  {
    echo "1) Bedrock role name 'assistant' in the history:"
    curl -s -o /tmp/l7_g.json -w 'HTTP %{http_code}\n' "$GURL" -H "x-goog-api-key: $GEMINI_API_KEY" -H "Content-Type: application/json" \
      -d '{"contents":[{"role":"user","parts":[{"text":"Hi"}]},{"role":"assistant","parts":[{"text":"Hello!"}]},{"role":"user","parts":[{"text":"Say OK."}]}]}'
    python3 -c 'import json; e=json.load(open("/tmp/l7_g.json")).get("error",{}); print(" ", e.get("status"), "-", (e.get("message") or "")[:200])'
    echo "2) Bedrock field inferenceConfig/maxTokens instead of generationConfig/maxOutputTokens:"
    curl -s -o /tmp/l7_g.json -w 'HTTP %{http_code}\n' "$GURL" -H "x-goog-api-key: $GEMINI_API_KEY" -H "Content-Type: application/json" \
      -d '{"contents":[{"role":"user","parts":[{"text":"Say OK."}]}],"inferenceConfig":{"maxTokens":16}}'
    python3 -c 'import json; e=json.load(open("/tmp/l7_g.json")).get("error",{}); print(" ", e.get("status"), "-", (e.get("message") or "")[:200])'
    echo "3) No API key header:"
    curl -s -o /tmp/l7_g.json -w 'HTTP %{http_code}\n' "$GURL" -H "Content-Type: application/json" \
      -d '{"contents":[{"role":"user","parts":[{"text":"Say OK."}]}]}'
    python3 -c 'import json; e=json.load(open("/tmp/l7_g.json")).get("error",{}); print(" ", e.get("status"), "-", (e.get("message") or "")[:200])'
  } 2>&1 | save adv1_curl_failures
  cat "$OUT/adv1_curl_failures.txt"
  say "Advanced 1: store the key in Secrets Manager (not in code, Git or Terraform state)"
  if aws secretsmanager describe-secret --secret-id simplechat/gemini-api-key >/dev/null 2>&1; then
    echo "      secret already exists"
  else
    aws secretsmanager create-secret --name simplechat/gemini-api-key --secret-string "$GEMINI_API_KEY" --query Name --output text
  fi
  say "Advanced 1: change the code (Gemini generateContent) and Terraform (read one secret)"
  gemini_code_edit
  python3 -c 'import ast,sys; ast.parse(open("simplechat/lambda/index.py").read()); print("      index.py syntax OK")' || stop "index.py has a syntax error."
  cp "$TF/terraform.tfvars" /tmp/l7_tfvars_before_adv1
  tfvar model_id '"gemini-3.5-flash-lite"'
  ( cd "$TF" && terraform fmt lambda.tf >/dev/null )
  git diff simplechat | save adv1_diff
  plan_and_show adv1_gemini
  confirm "Deploy the Gemini version (expect: 1 to add, 1 to change, 0 to destroy)?"
  apply_saved adv1_gemini
  sleep 8
  say "Advanced 1: same question 3 times through Gemini"
  ask_same adv1_after 3
  grep version= /tmp/l7_answers.txt
  FN=$(cd "$TF" && terraform output -raw chat_lambda_function_name)
  aws logs tail "/aws/lambda/$FN" --since 10m --format short \
    --filter-pattern '?"Using model" ?"Gemini response" ?"Gemini HTTP error" ?REPORT ?Error' 2>&1 | save adv1_logs
  echo
  echo "Optional: ask the same question in the browser now (it uses Gemini)."
  read -r -p "Press Enter to restore Bedrock (or Ctrl+C to stop here and continue later with: bash lec07.sh adv1-restore) " _
  bash "$0" adv1-restore
  ;;

adv1-fix)
  need_login
  say "Advanced 1 fix: the failure from the first Gemini test (evidence)"
  { grep -E 'status=500|log: ' "$OUT/adv1_after.txt"; grep -E 'Gemini HTTP error|Error:' "$OUT/adv1_logs.txt"; } | tee /tmp/l7_fix_evidence.txt
  aws secretsmanager describe-secret --secret-id simplechat/gemini-api-key --query Name --output text >/dev/null 2>&1 \
    || stop "the secret simplechat/gemini-api-key is missing. Run: bash lec07.sh adv1"
  git status --short simplechat | grep -q . && stop "simplechat/ has edits. Restore them first (git status)."
  say "Advanced 1 fix: the same Gemini change as before, plus a retry for 429/500/503/504"
  gemini_code_edit
  gemini_retry_edit
  python3 -c 'import ast; ast.parse(open("simplechat/lambda/index.py").read()); print("      index.py syntax OK")' \
    || { git restore simplechat; stop "index.py has a syntax error; nothing was deployed."; }
  write_retry_check
  say "Advanced 1 fix: offline check of the retry (no network, no AWS)"
  python3 -B lectures/07/gemini_retry_check.py simplechat/lambda/index.py 2>&1 | save adv1_fix_offline_check
  cat "$OUT/adv1_fix_offline_check.txt"
  grep -q '^FAIL\|Traceback' "$OUT/adv1_fix_offline_check.txt" \
    && { git restore simplechat; stop "the offline check failed; nothing was deployed. Send me the output."; }
  ( cd "$TF" && terraform fmt lambda.tf >/dev/null )
  tfvar model_id '"gemini-3.5-flash-lite"'
  git diff simplechat | save adv1_fix_diff
  plan_and_show adv1_fix
  confirm "Deploy the Gemini version with the retry (expect: 1 to add, 1 to change, 0 to destroy)?"
  apply_saved adv1_fix
  sleep 8
  say "Advanced 1 fix: same question 10 times through Gemini (about 1-2 minutes)"
  T0=$(date +%s)
  : > /tmp/l7_answers.txt
  for i in $(seq 1 10); do invoke "" "$QUESTION"; sleep 4; done
  { echo "Question: $QUESTION"; echo; cat /tmp/l7_answers.txt; } | save adv1_fix_after
  sleep 5
  FN=$(cd "$TF" && terraform output -raw chat_lambda_function_name)
  aws logs tail "/aws/lambda/$FN" --since "$(( ($(date +%s) - T0) / 60 + 2 ))m" --format short \
    --filter-pattern '?"Using model" ?"Gemini response" ?"Gemini HTTP error" ?"Gemini retry" ?"Gemini recovered" ?REPORT ?Error' \
    2>&1 | save adv1_fix_logs
  {
    echo "calls: 10"
    echo "HTTP 200 returned to the app: $(grep -c 'status=200' /tmp/l7_answers.txt)"
    echo "HTTP 500 returned to the app: $(grep -c 'status=500' /tmp/l7_answers.txt)"
    echo "Gemini errors seen inside Lambda: $(grep -c 'Gemini HTTP error' "$OUT/adv1_fix_logs.txt")"
    echo "retries: $(grep -c 'Gemini retry' "$OUT/adv1_fix_logs.txt")"
    echo "calls saved by a retry: $(grep -c 'Gemini recovered' "$OUT/adv1_fix_logs.txt")"
  } | save adv1_fix_counts
  cat "$OUT/adv1_fix_counts.txt"
  git add lectures/07/gemini_retry_check.py
  echo
  read -r -p "Press Enter to restore Bedrock (or Ctrl+C to stop here and continue later with: bash lec07.sh adv1-restore) " _
  L7_RESTORE_NAME=adv1_fix_restore \
  L7_RESTORE_MSG="Lecture 07 Advanced 1 fix: retry for Gemini 503/429, offline check, 10 calls, restore (redacted)" \
    bash "$0" adv1-restore
  ;;

adv1-restore)
  need_login
  R=${L7_RESTORE_NAME:-adv1_restore}
  say "Advanced 1: restore Bedrock before Advanced 2"
  git restore simplechat/lambda/index.py simplechat/terraform/lambda.tf
  tfvar model_id '"us.amazon.nova-lite-v1:0"'
  git status --short simplechat | save "${R}_git_status"
  plan_and_show "$R"
  confirm "Restore Bedrock (expect: 0 to add, 1 to change, 1 to destroy: the secret permission)?"
  apply_saved "$R"
  sleep 5
  : > /tmp/l7_answers.txt; invoke "" "$QUESTION"
  { echo "Question: $QUESTION"; cat /tmp/l7_answers.txt; } | save "${R}_check"
  grep version= /tmp/l7_answers.txt
  commit_push "${L7_RESTORE_MSG:-Lecture 07 Advanced 1: Gemini API through Secrets Manager, failures, restore (redacted)}"
  echo; echo "Next: bash lec07.sh adv2"
  ;;

adv2)
  need_login
  say "Advanced 2-1: start from the Basic baseline"
  git status --short simplechat | save adv2_start_git_status
  [ -s "$OUT/adv2_start_git_status.txt" ] && stop "simplechat/ has edits. Restore them first (git status)."
  ( cd "$TF" && terraform plan -no-color -detailed-exitcode ) > /tmp/l7_check.txt 2>&1; rc=$?
  grep -E 'No changes|Plan:' /tmp/l7_check.txt | save adv2_start_plan
  [ $rc -eq 0 ] || stop "terraform does not report 'No changes'. Check before Advanced 2."
  say "Advanced 2-1 step 1: publish versions and put a 'live' alias in front"
  python3 - "$TF" <<'PY'
import sys, pathlib
tf = pathlib.Path(sys.argv[1])
lam = (tf / "lambda.tf").read_text(encoding="utf-8")
if "publish" not in lam:
    old = "  source_code_hash = data.archive_file.chat_lambda.output_base64sha256\n"
    assert old in lam
    lam = lam.replace(old, old + "  publish          = true # Lecture 07 Advanced 2: keep each version (Blue/Green)\n", 1)
    (tf / "lambda.tf").write_text(lam, encoding="utf-8")
(tf / "lambda_alias.tf").write_text('''# Lecture 07 Advanced 2: the "live" alias that API Gateway calls (Blue/Green and canary)
resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = aws_lambda_function.chat.function_name
  function_version = coalesce(var.stable_version, aws_lambda_function.chat.version)

  # Route traffic to the newest version only when canary_weight is greater than zero.
  dynamic "routing_config" {
    for_each = var.canary_weight > 0 ? [1] : []
    content {
      additional_version_weights = {
        (aws_lambda_function.chat.version) = var.canary_weight
      }
    }
  }

  lifecycle {
    precondition {
      condition     = var.canary_weight == 0 || (var.stable_version != null && var.stable_version != aws_lambda_function.chat.version)
      error_message = "When canary_weight is greater than zero, set stable_version to an earlier version."
    }
  }
}
''', encoding="utf-8")
var = (tf / "variables.tf").read_text(encoding="utf-8")
if "stable_version" not in var:
    var = var.rstrip("\n") + '''

variable "stable_version" {
  description = "Primary version (Blue) for the live alias. A null value uses the latest version."
  type        = string
  default     = null
}

variable "canary_weight" {
  description = "Fraction routed to the latest version (Green), from 0 inclusive to 1 exclusive."
  type        = number
  default     = 0

  validation {
    condition     = var.canary_weight >= 0 && var.canary_weight < 1
    error_message = "canary_weight must be greater than or equal to 0 and less than 1."
  }
}
'''
    (tf / "variables.tf").write_text(var, encoding="utf-8")
out = (tf / "outputs.tf").read_text(encoding="utf-8")
if "chat_lambda_latest_version" not in out:
    out = out.rstrip("\n") + '''

output "chat_lambda_latest_version" {
  value = aws_lambda_function.chat.version
}
'''
    (tf / "outputs.tf").write_text(out, encoding="utf-8")
api = (tf / "api_gateway.tf").read_text(encoding="utf-8")
if "aws_lambda_alias.live" not in api:
    old_uri = "  uri                     = aws_lambda_function.chat.invoke_arn\n"
    assert old_uri in api
    api = api.replace(old_uri, "  uri                     = aws_lambda_alias.live.invoke_arn # Lecture 07 Advanced 2\n", 1)
    old_perm = "  function_name = aws_lambda_function.chat.function_name\n  principal     = \"apigateway.amazonaws.com\"\n"
    assert old_perm in api
    api = api.replace(old_perm, "  function_name = aws_lambda_function.chat.function_name\n  qualifier     = aws_lambda_alias.live.name # Lecture 07 Advanced 2\n  principal     = \"apigateway.amazonaws.com\"\n", 1)
    (tf / "api_gateway.tf").write_text(api, encoding="utf-8")
print("      alias files written")
PY
  ( cd "$TF" && terraform fmt >/dev/null )
  git add -N simplechat/terraform/lambda_alias.tf
  git diff simplechat | save adv2_alias_diff
  plan_and_show adv2_alias
  confirm "Add the alias (expect: 3 to add, 3 to change, 2 to destroy)?"
  apply_saved adv2_alias
  BLUE=$(cd "$TF" && terraform output -raw chat_lambda_latest_version)
  echo "      Blue = version $BLUE"
  sleep 60   # permission propagation
  : > /tmp/l7_answers.txt; invoke live "Hello"
  cat /tmp/l7_answers.txt | save adv2_alias_check
  commit_push "Lecture 07 Advanced 2-1: Lambda alias for Blue/Green (redacted)" simplechat/terraform
  say "Advanced 2-1 step 2: acceptance criteria (set before Green)"
  cat <<EOF | tee "$OUT/adv2_criteria.txt"
Green passes only if all of these hold on the canary sample:
  1. zero errors (status 200 for every Green call)
  2. median Lambda duration of Green at most 2 x Blue (cold starts with Init Duration excluded)
  3. every Green answer is complete (stopReason end_turn) and answers the question
If Green has fewer than 3 calls in 30, invoke 30 more (at most 2 extra rounds) before deciding.
EOF
  say "Advanced 2-1 step 3: Green = Nova Micro, 10% canary"
  tfvar model_id '"us.amazon.nova-micro-v1:0"'
  tfvar stable_version "\"$BLUE\""
  tfvar canary_weight 0.1
  plan_and_show adv2_green
  confirm "Publish Green and send it 10% (expect: 0 to add, 2 to change, 0 to destroy)?"
  apply_saved adv2_green
  GREEN=$(cd "$TF" && terraform output -raw chat_lambda_latest_version)
  echo "      Green = version $GREEN"
  echo "BLUE=$BLUE GREEN=$GREEN" > "$OUT/adv2_versions.txt"
  sleep 10
  say "Advanced 2-1 step 4: 30 calls through the alias"
  : > /tmp/l7_answers.txt
  for round in 1 2 3; do
    for i in $(seq 1 30); do invoke live "Hello" >/dev/null; done
    n=$(grep -c "version=$GREEN " /tmp/l7_answers.txt)
    echo "      after round $round: Green calls = $n"
    [ "$n" -ge 3 ] && break
  done
  redact < /tmp/l7_answers.txt > "$OUT/adv2_canary_calls.txt"
  python3 - "$OUT/adv2_canary_calls.txt" "$BLUE" "$GREEN" <<'PY' | tee "$OUT/adv2_canary_table.txt"
import re, statistics, sys
path, blue, green = sys.argv[1:]
rows = [l for l in open(path, encoding="utf-8") if l.startswith("version=")]
def field(l, k):
    m = re.search(rf"{k}=(\S+)", l); return m.group(1) if m else None
print("| Version | Calls | Errors | Model | Median duration (ms, warm) | Cold starts | Median output tokens | Stop reasons |")
print("|---|---|---|---|---|---|---|---|")
for v, label in ((blue, "Blue"), (green, "Green")):
    mine = [l for l in rows if field(l, "version") == v]
    errors = sum(1 for l in mine if field(l, "status") != "200")
    warm = [float(field(l, "duration_ms")) for l in mine if "init_ms=" not in l and field(l, "duration_ms") not in (None, "-")]
    outs = [int(field(l, "out")) for l in mine if (field(l, "out") or "-").isdigit()]
    models = sorted({field(l, "model") for l in mine})
    stops = sorted({field(l, "stop") for l in mine})
    print(f"| {label} (v{v}) | {len(mine)} | {errors} | {', '.join(models)} | "
          f"{statistics.median(warm):.0f} | {sum(1 for l in mine if 'init_ms=' in l)} | "
          f"{statistics.median(outs) if outs else '-'} | {', '.join(stops)} |" if warm else
          f"| {label} (v{v}) | {len(mine)} | {errors} | {', '.join(models)} | - | - | - | {', '.join(stops)} |")
PY
  FN=$(cd "$TF" && terraform output -raw chat_lambda_function_name)
  aws logs tail "/aws/lambda/$FN" --since 15m --format short \
    --filter-pattern '?"Using model" ?"Bedrock response" ?REPORT ?Error' 2>&1 | tail -40 | save adv2_canary_logs
  echo
  echo "Green answers (criterion 3: complete and relevant):"
  grep -A1 "^version=$GREEN " "$OUT/adv2_canary_calls.txt" | grep 'answer:' | cut -c1-200
  echo
  verdict=""
  while [ "$verdict" != pass ] && [ "$verdict" != fail ]; do
    read -r -p ">>> Compare with the criteria above. Does Green pass? (type pass or fail): " verdict
    verdict=$(printf '%s' "$verdict" | tr 'A-Z' 'a-z' | tr -d ' ')
  done
  echo "Decision on the canary: $verdict" | tee "$OUT/adv2_decision.txt"
  if [ "$verdict" = pass ]; then
    say "Advanced 2-1 step 5: switch all traffic to Green"
    tfvar stable_version "\"$GREEN\""
    tfvar canary_weight 0
    plan_and_show adv2_switch
    confirm "Switch 100% to Green (expect: 0 to add, 1 to change: the alias)?"
    apply_saved adv2_switch
    : > /tmp/l7_answers.txt
    for i in $(seq 1 10); do invoke live "Hello" >/dev/null; done
    grep -o 'version=[0-9]*' /tmp/l7_answers.txt | sort | uniq -c | save adv2_after_switch
    cat "$OUT/adv2_after_switch.txt"
  else
    echo "Green failed the criteria, so it is not switched to 100%. The rollback below removes the 10% canary." | tee -a "$OUT/adv2_decision.txt"
  fi
  say "Advanced 2-1 step 6: roll back to Blue, timed"
  tfvar stable_version "\"$BLUE\""
  tfvar canary_weight 0
  plan_and_show adv2_rollback
  confirm "Roll back to Blue (expect: 0 to add, 1 to change: the alias)?"
  t0=$(date +%s.%N)
  apply_saved adv2_rollback
  t1=$(date +%s.%N)
  ok=0; tries=0
  while [ $ok -lt 5 ] && [ $tries -lt 40 ]; do
    tries=$((tries+1))
    v=$(invoke live "Hello" | grep -o 'version=[0-9]*' | cut -d= -f2)
    if [ "$v" = "$BLUE" ]; then ok=$((ok+1)); else ok=0; fi
  done
  t2=$(date +%s.%N)
  python3 -c "import sys; a,b,c=map(float,sys.argv[1:]); print(f'apply: {b-a:.1f} s | apply + 5 calls in a row on Blue: {c-a:.1f} s | calls made: $tries')" "$t0" "$t1" "$t2" | tee "$OUT/adv2_rollback_time.txt"
  say "Advanced 2-1 step 7: change the alias outside Terraform (drift)"
  aws lambda update-alias --function-name "$FN" --name live --function-version "$GREEN" --query 'FunctionVersion' --output text | sed 's/^/alias now points to version /' | save adv2_drift_cli
  ( cd "$TF" && terraform plan -no-color -detailed-exitcode ) > /tmp/l7_drift.txt 2>&1; echo "exit=$?" >> /tmp/l7_drift.txt
  redact < /tmp/l7_drift.txt | grep -vE '^\s*$' | grep -E 'aws_lambda_alias|function_version|Plan:|No changes|exit=|drift|changed outside' | save adv2_drift_plan
  cat "$OUT/adv2_drift_plan.txt"
  echo "Terraform code says Blue (version $BLUE). The code is the source of truth, so reconcile by applying it."
  plan_and_show adv2_reconcile
  confirm "Reconcile: set the alias back to the version in the code?"
  apply_saved adv2_reconcile
  ( cd "$TF" && terraform plan -no-color -detailed-exitcode ) > /tmp/l7_check.txt 2>&1; echo "exit=$?" >> /tmp/l7_check.txt
  grep -E 'No changes|Plan:|exit=' /tmp/l7_check.txt | save adv2_after_reconcile
  cat "$OUT/adv2_after_reconcile.txt"
  commit_push "Lecture 07 Advanced 2-1: canary, switch, rollback, drift (redacted)" simplechat/terraform
  echo; echo "Next: bash lec07.sh prep22, then the AI part (2-2)."
  ;;

prep22)
  need_login
  say "Advanced 2-2 preparation: Blue model back to Nova Lite, no canary"
  tfvar model_id '"us.amazon.nova-lite-v1:0"'
  tfvar canary_weight 0
  plan_and_show prep22
  confirm "Publish a Nova Lite version (the alias stays on Blue)?"
  apply_saved prep22
  ( cd "$TF" && terraform output -raw chat_lambda_latest_version ) | sed 's/^/latest version: /' | save prep22_version
  cat "$OUT/prep22_version.txt"
  commit_push "Lecture 07 Advanced 2-2: preparation (redacted)"
  ;;

canary22)
  need_login
  BLUE=$(grep -oE 'stable_version *= *"[0-9]+"' "$TF/terraform.tfvars" | grep -oE '[0-9]+')
  GREEN=$(cd "$TF" && terraform output -raw chat_lambda_latest_version)
  : > /tmp/l7_answers.txt
  for round in 1 2 3; do
    for i in $(seq 1 30); do invoke live "$QUESTION" >/dev/null; done
    [ "$(grep -c "version=$GREEN " /tmp/l7_answers.txt)" -ge 3 ] && break
  done
  redact < /tmp/l7_answers.txt > "$OUT/adv22_canary_calls.txt"
  grep -o 'version=[0-9]*' /tmp/l7_answers.txt | sort | uniq -c
  echo "Blue=v$BLUE Green=v$GREEN. Details: lectures/07/runs/adv22_canary_calls.txt (answers, stop reasons, tokens, durations)"
  ;;

status)
  git branch --show-current; git status --short
  need_login
  ( cd "$TF" && terraform plan -no-color -detailed-exitcode ) > /tmp/l7_check.txt 2>&1; echo "exit=$?" >> /tmp/l7_check.txt
  grep -E 'No changes|Plan:|exit=' /tmp/l7_check.txt
  ;;

cleanup)
  need_login
  L7_API_ID=$(api_id)
  say "Cleanup: hide the API id in files saved earlier"
  if [ -n "$L7_API_ID" ]; then
    n=$(grep -l "$L7_API_ID" "$OUT"/*.txt 2>/dev/null | wc -l)
    sed -i "s/$L7_API_ID/<API_ID>/g" "$OUT"/*.txt
    echo "      files fixed: $n"
  fi
  say "Cleanup: destroy plan (saved, like every other change)"
  ( cd "$TF" && terraform plan -destroy -no-color -out=day7.tfplan ) > /tmp/l7_plan.txt 2>&1 || { tail -20 /tmp/l7_plan.txt | redact; stop "destroy plan failed."; }
  grep -E '^Plan:|will be destroyed' /tmp/l7_plan.txt | redact | tee "$OUT/cleanup_plan.txt" | tail -3
  echo "      resources to destroy: $(grep -c 'will be destroyed' "$OUT/cleanup_plan.txt")"
  confirm "Destroy ALL simplechat resources in your AWS account (expect about 37 to destroy, 0 to add)?"
  ( cd "$TF" && terraform apply -no-color day7.tfplan ) > /tmp/l7_destroy.txt 2>&1
  redact < /tmp/l7_destroy.txt > "$OUT/cleanup_destroy_log.txt"
  grep -E '^(Destroy|Apply) complete|^Error' /tmp/l7_destroy.txt | redact | tee "$OUT/cleanup_destroy.txt"
  grep -qE '^(Destroy|Apply) complete' /tmp/l7_destroy.txt || stop "destroy did not complete; see lectures/07/runs/cleanup_destroy_log.txt"
  ( cd "$TF" && terraform state list ) 2>&1 | wc -l | sed 's/^/      resources left in the state: /' | tee -a "$OUT/cleanup_destroy.txt"
  say "Cleanup: state bucket (type the bucket name it shows, then Enter)"
  ./simplechat/scripts/delete-state-bucket.sh 2>&1 | tee /tmp/l7_bucket.txt
  redact < /tmp/l7_bucket.txt | tail -3 > "$OUT/cleanup_state_bucket.txt"
  say "Cleanup: Gemini secret"
  aws secretsmanager delete-secret --secret-id simplechat/gemini-api-key --force-delete-without-recovery \
    --query Name --output text 2>&1 | save cleanup_secret
  cat "$OUT/cleanup_secret.txt"
  date -u '+cleanup finished %Y-%m-%d %H:%M UTC' | tee "$OUT/cleanup_time.txt"
  say "Cleanup: fill the Cleanup section of lectures/07/answer.md"
  python3 - "$OUT" lectures/07/answer.md <<'PY2'
import datetime, pathlib, re, sys
out, ans = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
if not ans.exists() or "## Cleanup" not in ans.read_text(encoding="utf-8"):
    sys.exit("      answer.md has no Cleanup section; fill it by hand")
read = lambda n: (out / n).read_text(encoding="utf-8") if (out / n).exists() else ""
plan = next((l for l in read("cleanup_plan.txt").splitlines() if l.startswith("Plan:")), "(not found)")
done = next((l for l in read("cleanup_destroy.txt").splitlines() if re.match(r"(Destroy|Apply) complete", l)), "(not found)")
left = re.search(r"resources left in the state: (\d+)", read("cleanup_destroy.txt"))
bucket = next((l for l in read("cleanup_state_bucket.txt").splitlines() if l.startswith("Deleted bucket")), "(not found)")
secret = read("cleanup_secret.txt").strip() or "(not found)"
now = datetime.datetime.now(datetime.timezone.utc)
dhaka = now.astimezone(datetime.timezone(datetime.timedelta(hours=6)))
text = ans.read_text(encoding="utf-8")
head = text[:text.index("## Cleanup")]
ans.write_text(head + f"""## Cleanup

- Cleanup status: **done** on {now:%Y-%m-%d %H:%M} UTC ({dhaka:%H:%M} Dhaka time) with `bash lec07.sh cleanup`. The destroy was saved as a plan first (`terraform plan -destroy -out=day7.tfplan` → `{plan}`), read, and then applied from that file.
- Final `terraform destroy` line: `{done}`
- Resources left in the Terraform state afterwards: {left.group(1) if left else "(not checked)"}
- Final state bucket deletion line: `{bucket}`
- Gemini API key secret deleted without recovery: `{secret}` (it cost about USD 0.40 per month while stored).
- Saved outputs: `runs/cleanup_plan.txt`, `runs/cleanup_destroy.txt`, `runs/cleanup_state_bucket.txt`, `runs/cleanup_secret.txt`, `runs/cleanup_time.txt`.
""", encoding="utf-8")
print("      Cleanup section filled")
PY2
  commit_push "Lecture 07 cleanup (redacted)" lectures/07/answer.md
  echo "Also check in the AWS console that S3, CloudFront, Lambda, API Gateway, Cognito and CloudWatch Logs are empty."
  ;;

*)
  sed -n '2,20p' "$0"
  ;;
esac
