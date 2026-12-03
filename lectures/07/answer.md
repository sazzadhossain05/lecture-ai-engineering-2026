# Lecture 07 answers

All work was done on 2026-12-03 in GitHub Codespaces on branch `lec07`, with the course AWS account (SSO role `Student`, region `us-east-1`) and Terraform 1.17.2. Every saved output is in [`runs/`](runs/). Account IDs, emails, the app URL, the API id, pool and client ids are replaced with `<...>` in every saved file. Log times are UTC (Dhaka is UTC+6).

To make each stage repeatable, I ran the course commands through one helper script, [`lec07.sh`](lec07.sh) (for example `bash lec07.sh impl`). Every change follows the same rule: `terraform plan -out=day7.tfplan`, read the summary, type `yes`, then `terraform apply day7.tfplan`.

## Exercise

<!-- Leave unfinished steps blank. Omit account IDs, emails, tokens, passwords and public app URLs. The STS ARN includes your email. Copy plan excerpts using the redacted command from STEP 3 item 5. -->

- STEP 3 final plan line: `Plan: 36 to add, 0 to change, 0 to destroy.` (all 36 are `create`; [step3_summary.txt](runs/step3_summary.txt))
- STEP 3 block from `# aws_lambda_function.chat will be created` through the closing brace (redacted with the STEP 3 item 5 command; [step3_lambda_block.txt](runs/step3_lambda_block.txt)):

```text
  # aws_lambda_function.chat will be created
  + resource "aws_lambda_function" "chat" {
      + architectures                  = (known after apply)
      + arn                            = (known after apply)
      + code_sha256                    = (known after apply)
      + filename                       = "./.build/chat_lambda.zip"
      + function_name                  = "simplechat-chat"
      + handler                        = "index.lambda_handler"
      + id                             = (known after apply)
      + invoke_arn                     = (known after apply)
      + last_modified                  = (known after apply)
      + memory_size                    = 128
      + package_type                   = "Zip"
      + publish                        = false
      + qualified_arn                  = (known after apply)
      + qualified_invoke_arn           = (known after apply)
      + region                         = "us-east-1"
      + reserved_concurrent_executions = -1
      + response_streaming_invoke_arn  = (known after apply)
      + role                           = (known after apply)
      + runtime                        = "python3.14"
      + signing_job_arn                = (known after apply)
      + signing_profile_version_arn    = (known after apply)
      + skip_destroy                   = false
      + source_code_hash               = "97za2F2JQ5p2DkQFhVZZKgsRebHPG5rElraaqnXIPoM="
      + source_code_size               = (known after apply)
      + tags_all                       = {
          + "Environment" = "Dev"
          + "ManagedBy"   = "Terraform"
          + "Project"     = "simplechat"
        }
      + timeout                        = 30
      + version                        = (known after apply)

      + environment {
          + variables = {
              + "MODEL_ID"                = "us.amazon.nova-lite-v1:0"
              + "SHARED_BEDROCK_ROLE_ARN" = "arn:aws:iam::<ACCOUNT_ID>:role/simplechat-shared-bedrock"
            }
        }

      + ephemeral_storage (known after apply)

      + logging_config (known after apply)

      + tracing_config (known after apply)
    }
```

- STEP 4 final apply line: `Apply complete! Resources: 36 added, 0 changed, 0 destroyed.`
- STEP 4 `cloudfront_distribution_id`: `E1N6OWDSQ3KVFB`
- STEP 5 unauthenticated API result (first curl line): `HTTP/2 401` (with `x-amzn-errortype: UnauthorizedException`; [step5_curl_unauthenticated.txt](runs/step5_curl_unauthenticated.txt))
- STEP 5 Lambda logs (filtered using the command in the exercise; the answer text in the middle of the `Bedrock response` line is shortened here, the full line is in [step5_logs.txt](runs/step5_logs.txt)):

```text
2026-12-03T08:47:42 Using model: us.amazon.nova-lite-v1:0
2026-12-03T08:47:47 Bedrock response: {"output": {"message": {"content": [{"text": "Amazon S3 (Simple Storage Service) versioning is a feature that enables you to keep multiple variants of an object in the same bucket. [... answer text shortened ...] By enabling versioning, you can add an extra layer of protection to your data stored in Amazon S3."}], "role": "assistant"}}, "stopReason": "end_turn", "usage": {"inputTokens": 14, "outputTokens": 439, "totalTokens": 453, "cacheReadInputTokenCount": 0, "cacheWriteInputTokenCount": 0}}
2026-12-03T08:47:47 REPORT RequestId: 5980c66a-33eb-479f-9eb8-e1cf7d0f60c3	Duration: 6934.89 ms	Billed Duration: 7315 ms	Memory Size: 128 MB	Max Memory Used: 92 MB	Init Duration: 379.50 ms
```

- Observations and questions
  1. In STEP 1 my own account's Bedrock answered `ThrottlingException ... Too many tokens per day` ([step1_bedrock.txt](runs/step1_bedrock.txt)). The deployed Lambda handled this as designed: at 08:47:43 the log shows `Switching to the shared Bedrock role (temporary, for lecture 7)`. This first call took 6.9 s (cold start, role switch and a 439-token answer).
  2. The browser shows the answer as raw Markdown (`###`, `**`), because the React page prints the text as it is.
  3. The 401 response came through CloudFront (`via: 1.1 ... cloudfront.net`, `x-amz-cf-pop: BOM78-P9`, `x-cache: Error from cloudfront`). `api_gateway.tf` sets no `endpoint_configuration`, so the REST API uses the default edge-optimized endpoint, which uses AWS-managed CloudFront in front of API Gateway.
  4. The invitation email's automatic "copy code" suggestion in my mail app picked the wrong text. Copying the 8-character temporary password from the message body worked.
  5. After **Rebuild Container**, `git push` failed: old Git LFS hooks were still in `.git/hooks`, but the new image has no `git-lfs`. The course repository has no `.gitattributes`, so I moved the four LFS hooks to a side folder (not deleted) and pushing worked again. The `postCreateCommand` (`pipx install uv && uv sync --frozen`) also failed after the rebuild; Lecture 07 does not need it.
  6. The English materials still contain Japanese comments in `terraform.tfvars.example`, `variables.tf` and `index.py`.
  7. Question: is the edge-optimized API endpoint intended? The page is already served by our own CloudFront distribution, so a Regional endpoint behind the same distribution might be simpler.

## Homework

<!-- Proceed in order and submit what you complete. -->

- Progress (Basic / Implementation / Advanced 1 / Advanced 2): **all four levels done.** Advanced 1 also includes a fix (retry) for a failure I observed, and Advanced 2 includes both 2-1 and 2-2. Cleanup is recorded at the end.
- Work performed: deploy and verify (STEP 1–5) → Basic checks → Implementation (system prompt, compare, roll back) → Advanced 1 (Gemini through Secrets Manager, failure, fix, restore Bedrock) → Advanced 2-1 (alias, canary, switch, timed rollback, drift) → Advanced 2-2 (the same with GitHub Copilot agent mode and my approval at every stop). After Implementation and Advanced 1, `git status` under `simplechat/` was empty and `terraform plan` said `No changes` before the next level ([impl_final_check.txt](runs/impl_final_check.txt), [adv2_start_plan.txt](runs/adv2_start_plan.txt)).
- Basic results (operation, access, architecture and monthly estimate): see the subsections below.
- Where you used AI and what you verified yourself: the AI agent (GitHub Copilot agent mode) is used in Advanced 2-2, as the task asks; details are in that section. What I checked myself: every plan summary before typing `yes` (counts, affected resources, and that the bucket and distribution are never replaced), the answers in the browser and in the saved files, and in 2-2 each of Copilot's commands before allowing it and each of its four reports before approving. The medians and costs in this file are computed from the raw call lines in `runs/`, and the saved files were searched for 12-digit numbers, emails, the app domain and the API id before pushing.
- Observations and questions: listed under each level.

### Basic

**Operation (from the logs of the browser call, STEP 5).** Time 2026-12-03 08:47:42 UTC; model `us.amazon.nova-lite-v1:0` (the same as `terraform output model_id`, [basic_model_id.txt](runs/basic_model_id.txt)); tokens 14 input, 439 output, 453 total; `stopReason` `end_turn`; Lambda duration 6,934.89 ms (billed 7,315 ms), init 379.50 ms, 92 MB used of 128 MB.

I then sent the same question 3 more times directly to the Lambda function ([basic_same_question.txt](runs/basic_same_question.txt)):

| Call | Input tokens | Output tokens | Stop reason | Duration (ms) |
|---|---|---|---|---|
| 1 | 14 | 512 | `max_tokens` | 2,296.94 |
| 2 | 14 | 512 | `max_tokens` | 3,417.27 |
| 3 | 14 | 512 | `max_tokens` | 2,925.84 |

All three answers were cut off at the `maxTokens = 512` limit. This is the reason for my Implementation change.

**Access: who can do what** ([basic_access.txt](runs/basic_access.txt), [step5_curl_unauthenticated.txt](runs/step5_curl_unauthenticated.txt)):

| Action | Who | Evidence |
|---|---|---|
| See the page | Anyone who has the URL. The page is only the static UI; it contains no answers or user data. | App URL without sign-in: HTTP `200` |
| Read the website bucket directly | Nobody. Only the CloudFront distribution may read it. | Direct S3 object request: HTTP `403`; all four public access block settings are `true`; the bucket policy allows `s3:GetObject` only for `cloudfront.amazonaws.com` with `AWS:SourceArn` = this distribution |
| Call the chat API (`POST /chat`) | Only signed-in users with a valid Cognito ID token | Without a token: HTTP `401`; authorizer type `COGNITO_USER_POOLS` |
| Sign up | Nobody. Users are created only by the administrator (Terraform). | `AllowAdminCreateUserOnly` = `True`; users in the pool: `1` (the email in `terraform.tfvars`) |
| Change the infrastructure | Only the course SSO role running Terraform | Role check `AWSReservedSSO_Student_` ([step1_role.txt](runs/step1_role.txt)) |

So sign-in is needed for chatting (and therefore for Bedrock cost), but not for loading the page.

**Architecture roles mapped to `terraform state list`** ([basic_state_list.txt](runs/basic_state_list.txt)). The list has 44 lines: the 36 managed resources from STEP 4 plus 8 `data` sources, which Terraform only reads.

| Role | Resources |
|---|---|
| Page files (private storage) | `aws_s3_bucket.website`, `aws_s3_bucket_public_access_block.website`, `aws_s3_bucket_policy.website`, `aws_s3_bucket_cors_configuration.website`, `aws_s3_object.index_html`, `aws_s3_object.config_js`, `aws_s3_object.frontend["assets/index-CcxwEGk7.css"]`, `aws_s3_object.frontend["assets/index-DXK_Cz3P.js"]` |
| Delivery over HTTPS | `aws_cloudfront_distribution.website`, `aws_cloudfront_origin_access_control.website` (data: `aws_cloudfront_cache_policy.caching_optimized`, `aws_cloudfront_response_headers_policy.security_headers`, `aws_iam_policy_document.website_bucket`) |
| Sign-in | `aws_cognito_user_pool.chatbot`, `aws_cognito_user_pool_client.chatbot`, `aws_cognito_user.allowed[0]` |
| API | `aws_api_gateway_rest_api.chatbot`, `aws_api_gateway_resource.chat`, `aws_api_gateway_method.chat_post`, `aws_api_gateway_integration.chat_post`, `aws_api_gateway_authorizer.cognito`, `aws_api_gateway_deployment.chatbot`, `aws_api_gateway_stage.prod`; for CORS: `aws_api_gateway_method.options[...]`, `aws_api_gateway_integration.options[...]`, `aws_api_gateway_method_response.options[...]`, `aws_api_gateway_integration_response.options[...]`, `aws_api_gateway_gateway_response.cors[...]` |
| Chat logic | `aws_lambda_function.chat`, `aws_lambda_permission.api_gateway` (data: `archive_file.chat_lambda`) |
| Permissions of the function | `aws_iam_role.chat_lambda`, `aws_iam_role_policy.chat_lambda_bedrock` (`bedrock:InvokeModel`, `bedrock:InvokeModelWithResponseStream`, `sts:AssumeRole` for the shared role), `aws_iam_role_policy_attachment.chat_lambda_basic` (logs) (data: `aws_iam_policy_document.lambda_assume_role`, `aws_iam_policy_document.chat_lambda_bedrock`) |
| Logs | `aws_cloudwatch_log_group.chat_lambda` (7-day retention) |
| Account and region checks | data: `aws_caller_identity.current`, `aws_region.current` |
| Model | Amazon Bedrock (Nova Lite) is called by the Lambda function and is not a Terraform resource. The shared Bedrock role is in the course account. |

The Terraform state itself is in a separate S3 bucket created by `setup-state-bucket.sh` (with a lock file), not in the list.

**Monthly estimate** for 100 users × 10 questions × 20 days = **20,000 calls**, before free-tier discounts. Prices are on-demand, `us-east-1`, checked on 2026-12-03. Nova Lite rates are from the course slides (pages 95 and 97): USD 0.06 per 1M input tokens and USD 0.24 per 1M output tokens.

| Item | Assumption | Calculation | USD per month |
|---|---|---|---|
| Bedrock, single questions | 14 input tokens; mean output 493.75 tokens (439, 512, 512, 512 measured) | 20,000 × (14 × 0.06 + 493.75 × 0.24) / 1,000,000 | **2.39** |
| Bedrock, with history | Each user asks 10 questions in one conversation, so question *k* also sends the *k* − 1 earlier pairs (about 508 tokens each); mean input becomes about 2,299 tokens | 20,000 × (2,299 × 0.06 + 493.75 × 0.24) / 1,000,000 | **5.13** |
| Lambda | Mean warm duration 2.88 s, 128 MB, USD 0.20 per 1M requests, USD 0.0000166667 per GB-second | 7,200 GB-s × rate + 20,000 requests | 0.12 |
| API Gateway (REST) | USD 3.50 per 1M calls | 20,000 × 3.50 / 1,000,000 | 0.07 |
| CloudFront | One page load per user per day (2,000 loads); 250.7 kB per load after gzip (`compress = true`), 1.10 MB without; USD 0.085 per GB and USD 0.0100 per 10,000 HTTPS requests | 0.50 GB to 2.20 GB, 8,000 requests | 0.05 to 0.20 |
| S3 | About 1.1 MB stored; at most 8,000 GET requests (USD 0.0004 per 1,000) | | under 0.01 |
| CloudWatch Logs | About 4 kB of log per call (the `Bedrock response` line alone is 2.4 kB); USD 0.50 per GB ingested; 7-day retention | 0.08 GB × 0.50 | 0.04 |
| Cognito | 100 monthly active users; new user pools use the Essentials tier (USD 0.015 per MAU above 10,000 free) | 100 × 0.015 | 1.50 |
| **Total before free tier** | | | **about 4.2 (single questions) to 7.1 (with history)** |

Free tiers, if the account is eligible (I did not check eligibility): Cognito Essentials 10,000 MAU, CloudFront 1 TB and 10M requests (always free), Lambda 1M requests and 400,000 GB-s, CloudWatch Logs 5 GB, API Gateway 1M calls (12 months, new customers only). With them, the model cost (USD 2.4–5.1) is almost the whole bill. For single questions, output tokens are over 99% of the model cost, so limiting the answer length matters most; in long conversations the history makes input about half of it. The Terraform state bucket and the Gemini secret (Advanced 1, about USD 0.40 per month while stored) come on top.

Sources: [Bedrock pricing](https://aws.amazon.com/bedrock/pricing/) (Nova rates via the course slides), [Lambda](https://aws.amazon.com/lambda/pricing/), [API Gateway](https://aws.amazon.com/api-gateway/pricing/), [CloudFront pay-as-you-go](https://aws.amazon.com/cloudfront/pricing/pay-as-you-go/), [S3](https://aws.amazon.com/s3/pricing/), [CloudWatch](https://aws.amazon.com/cloudwatch/pricing/), [Cognito](https://aws.amazon.com/cognito/pricing/).

### Implementation

- Change and reason: I added one system prompt to the Bedrock request in `simplechat/lambda/index.py` ([impl_diff.txt](runs/impl_diff.txt)):

  ```python
  "system": [{"text": "Answer in at most three short sentences."}],  # Lecture 07 Implementation
  ```

  Reason: in Basic, all 3 answers hit `max_tokens` and were cut off, and output tokens are almost all of the model cost. A length instruction should give complete answers that are cheaper and faster.
- Plan differences (final line and changed resources): `Plan: 0 to add, 1 to change, 0 to destroy.` Only `aws_lambda_function.chat` changes in place, and only `source_code_hash` (`97za2F...` → `8ppwcC...`); 30 attributes and 4 blocks are unchanged ([impl_change_plan.txt](runs/impl_change_plan.txt)). Nothing is replaced.
- Before/after results for the same question ("What is Amazon S3 versioning, and why is it useful?", 3 calls each, [impl_before.txt](runs/impl_before.txt), [impl_after.txt](runs/impl_after.txt)):

| | Before | After |
|---|---|---|
| Input tokens | 14 | 22 (the instruction adds 8) |
| Output tokens | 512, 275, 238 | 24, 20, 22 |
| Stop reason | 1 × `max_tokens`, 2 × `end_turn` | 3 × `end_turn` |
| Warm duration (median of 2) | 1,980.69 ms | 496.43 ms |
| First call after deploy (cold) | 8,697.10 ms (init 362.81 ms) | 6,232.59 ms (init 341.35 ms) |
| Model cost per call | USD 0.0000828 (mean output 341.7) | USD 0.0000066 |

  Example after: "Amazon S3 versioning tracks changes to objects. It is useful for data recovery and auditing." The answers are complete and correct, but much less detailed: they no longer explain how version IDs work or warn that old versions add storage cost. For 20,000 calls this would cut the model cost from about USD 2.39 to USD 0.13 per month (−94%).
  Note: the "before" sample varies a lot (all 3 Basic calls were cut off, but here only 1 of 3), so 3 calls is a small sample.
- Rollback procedure and result: `git restore simplechat/lambda/index.py` → `git status --short simplechat` was empty → saved plan `Plan: 0 to add, 1 to change, 0 to destroy.` (the hash goes back to `97za2F...`) → apply. After the rollback the same question again gave 512 output tokens with `max_tokens`, and `terraform plan -detailed-exitcode` gave `No changes.` with exit code 0 ([impl_rollback_plan.txt](runs/impl_rollback_plan.txt), [impl_after_rollback.txt](runs/impl_after_rollback.txt), [impl_final_check.txt](runs/impl_final_check.txt)).

### Advanced 1

- Provider and model: Google Gemini API, model `gemini-3.5-flash-lite` (`generateContent`), free tier. Google's pricing page did not list this model when I checked on 2026-12-03, so I could not confirm the paid price. Free-tier inputs may be used to improve Google's products, so I sent only the public test question.
- API details (authentication and request/response format):

| | Bedrock (before) | Gemini (after) |
|---|---|---|
| Call | `bedrock_client.invoke_model(...)` with boto3 | HTTPS `POST https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent` with `urllib.request` (no new package; timeout 25 s, under API Gateway's 29 s) |
| Authentication | IAM role of the Lambda function (and the shared role) | Header `x-goog-api-key`, key read from Secrets Manager |
| Messages | `messages[].role` = `user`/`assistant`, `content: [{"text": ...}]` | `contents[].role` = `user`/`model`, `parts: [{"text": ...}]` |
| Settings | `inferenceConfig.maxTokens`, `temperature`, `topP` | `generationConfig.maxOutputTokens`, `temperature`, `topP` |
| Answer text | `output.message.content[0].text` | `candidates[0].content.parts[*].text` |
| Tokens and stop | `usage.inputTokens` / `outputTokens`, `stopReason` | `usageMetadata.promptTokenCount` / `candidatesTokenCount`, `finishReason` |

  The conversion happens only when sending to Gemini (`MODEL_ID` starts with `gemini`). The app still keeps `conversationHistory` with `user`/`assistant`, so the frontend contract did not change.
- How the API key was provided (omit the key): the Codespaces secret `GEMINI_API_KEY` was stored once with `aws secretsmanager create-secret --name simplechat/gemini-api-key` (AWS CLI, so the key never enters Terraform state). In `lambda.tf`, `data "aws_secretsmanager_secret"` reads only metadata; a new inline policy `gemini-secret-read` allows `secretsmanager:GetSecretValue` for this one secret; the Lambda function gets only the secret ARN (`GEMINI_SECRET_ARN`). `index.py` reads the value once and caches it while the instance is warm, like the Bedrock client. Plan: `Plan: 1 to add, 1 to change, 0 to destroy.` (create the policy; update code, `MODEL_ID` and `GEMINI_SECRET_ARN`) ([adv1_gemini_plan.txt](runs/adv1_gemini_plan.txt)).
- Observed failure and evidence for its cause and fix:
  1. Before deploying, I sent wrong requests on purpose ([adv1_curl_failures.txt](runs/adv1_curl_failures.txt)): the Bedrock field `inferenceConfig` → `HTTP 400 INVALID_ARGUMENT ... Unknown name "inferenceConfig"`; no key header → `HTTP 403 PERMISSION_DENIED`. The role name `assistant` was **accepted** (`HTTP 200`), unlike what I expected; I still convert it to `model`, the role name that the documentation uses.
  2. After deploying, 1 of 3 calls failed with HTTP 500 in the app ([adv1_after.txt](runs/adv1_after.txt), [adv1_logs.txt](runs/adv1_logs.txt)). The log shows the cause was Gemini, not my code: `Gemini HTTP error: 503` → `Error: HTTP Error 503: Service Unavailable`. It took 1,876 ms, so it was not a timeout.
  3. Fix: retry only 429/500/503/504, at most 3 attempts, waiting about 1 s then 2 s with jitter (or the server's `Retry-After` / `retryDelay`), and stop when the next wait would pass a 22-second budget. A wrong request (400) is not retried. Each error is logged on one line (the first version printed the JSON body over many lines, so the log filter kept only `Gemini HTTP error: 503 {`) ([adv1_fix_diff.txt](runs/adv1_fix_diff.txt)).
  4. Offline check without network or AWS, [gemini_retry_check.py](gemini_retry_check.py): **7 of 7 checks passed** (503 then OK, 503 twice then OK, 503 three times, 400 not retried, 429 asking for 40 s not retried, 429 with `Retry-After: 1`, and the Gemini request format). ([adv1_fix_offline_check.txt](runs/adv1_fix_offline_check.txt))
  5. Evidence from real traffic, 10 calls after deploying the fix ([adv1_fix_counts.txt](runs/adv1_fix_counts.txt), [adv1_fix_logs.txt](runs/adv1_fix_logs.txt)): **10 of 10 returned 200**. Gemini answered 503 twice (`This model is currently experiencing high demand ...`), and both calls recovered on the 2nd attempt after 1.1 s and 1.3 s. Those two calls took 5.56 s and 5.64 s; the other warm calls took 2.0–4.4 s.
- Results (for example Lambda logs):

```text
2026-12-03T09:37:25 Using model: gemini-3.5-flash-lite
2026-12-03T09:37:27 Gemini HTTP error: 503 (attempt 1/3) { "error": { "code": 503, "message": "This model is currently experiencing high demand. Spikes in demand are usually temporary. Please try again later.", "status": "UNAVAILABLE" } }
2026-12-03T09:37:27 Gemini retry: waiting 1.1 s before attempt 2
2026-12-03T09:37:31 Gemini recovered on attempt 2
2026-12-03T09:37:31 Gemini response: {"finishReason": "MAX_TOKENS", "usageMetadata": {"promptTokenCount": 15, "candidatesTokenCount": 508, "totalTokenCount": 523, "promptTokensDetails": [{"modality": "TEXT", "tokenCount": 15}], "serviceTier": "standard"}}
2026-12-03T09:37:31 REPORT RequestId: 5db259c7-3bbc-4b56-856d-7f29d34b8253	Duration: 5562.33 ms	Billed Duration: 5563 ms	Memory Size: 128 MB	Max Memory Used: 93 MB
```

  Compared with Bedrock: 15 input tokens (Bedrock 14). All 12 successful Gemini answers stopped with `MAX_TOKENS` (Nova Lite: 3 of 3 in Basic). Warm median 2,551.59 ms over 9 calls, including the 2 retried calls. Like Nova Lite, the answers use Markdown.
  Question: 5 of the 12 answers reported `candidatesTokenCount` above `maxOutputTokens = 512` (523, 549, 555, 635, 670) while `finishReason` was `MAX_TOKENS`. Does Gemini count output tokens differently from the limit it enforces?
- Restoration before Advanced 2 (final plan line and `Using model:`): `git restore simplechat/lambda/index.py simplechat/terraform/lambda.tf` and `model_id = "us.amazon.nova-lite-v1:0"` in `terraform.tfvars`, then `Plan: 0 to add, 1 to change, 1 to destroy.` (delete `aws_iam_role_policy.chat_lambda_gemini_secret`; Lambda code back to `97za2F...`, `MODEL_ID` back to Nova Lite, `GEMINI_SECRET_ARN` removed). After apply: `Using model: us.amazon.nova-lite-v1:0`, HTTP 200, `end_turn` ([adv1_fix_restore_plan.txt](runs/adv1_fix_restore_plan.txt), [adv1_fix_restore_check.txt](runs/adv1_fix_restore_check.txt)). I did this twice (after the first test and after the fix) with the same result. Before Advanced 2, `git status` under `simplechat/` was empty and the plan said `No changes.`

### Advanced 2

<!-- Redact IDs and emails. Use the redacted STEP 3 command for plan excerpts. -->

- 2-1 criteria set before Green ([adv2_criteria.txt](runs/adv2_criteria.txt)): Green passes only if (1) zero errors, (2) Green's median warm Lambda duration (calls with `Init Duration` excluded) is at most 2 × Blue's, and (3) every Green answer is complete (`end_turn`) and answers the question. If Green has fewer than 3 calls in 30, make 30 more calls (at most 2 extra rounds) before deciding.
- 2-1 Green change: `model_id = "us.amazon.nova-micro-v1:0"` (one change in `terraform.tfvars`), with `stable_version = "1"` and `canary_weight = 0.1`. Blue = version 1 (Nova Lite), Green = version 2 (Nova Micro) ([adv2_versions.txt](runs/adv2_versions.txt)).
- 2-1 final plan lines for alias, canary, switch and rollback:

| Stage | Plan line | What changes |
|---|---|---|
| Alias | `Plan: 3 to add, 3 to change, 2 to destroy.` | create `aws_lambda_alias.live`; `publish` false → true; the API integration now calls the alias; replace `aws_lambda_permission.api_gateway` (`qualifier = "live"` forces replacement) and `aws_api_gateway_deployment.chatbot` (new redeployment trigger); update the stage. The bucket and distribution are not touched. |
| Canary | `Plan: 0 to add, 2 to change, 0 to destroy.` | `MODEL_ID` Lite → Micro (publishes version 2); the alias gets `routing_config` |
| Switch | `Plan: 0 to add, 1 to change, 0 to destroy.` | alias `function_version` "1" → "2"; `routing_config` (`"2" = 0.1`) removed |
| Rollback | `Plan: 0 to add, 1 to change, 0 to destroy.` | alias `function_version` "2" → "1" only |

- 2-1 canary counts by version and observed differences: message "Hello" through the `live` alias. The first 30 calls gave Green 0 calls, so the script made 30 more (60 calls in total) ([adv2_canary_table.txt](runs/adv2_canary_table.txt), [adv2_canary_calls.txt](runs/adv2_canary_calls.txt)).

| Version | Calls | Errors | Model | Median warm duration | Cold starts | Median output tokens | Stop reasons |
|---|---|---|---|---|---|---|---|
| Blue (v1) | 56 | 0 | Nova Lite | 549 ms | 0 | 52 | 56 × `end_turn` |
| Green (v2) | 4 | 0 | Nova Micro | 478 ms | 1 (4,120.75 ms) | 54 | 4 × `end_turn` |

  Green got 4 of 60 calls (6.7%, target 10%). Its answers were normal greetings, like Blue's. Differences: Green's warm median is 0.87 × Blue's; the output length is about the same. A limit: "Hello" is an easy question (1 input token), so this canary tests errors and speed more than answer quality.
- 2-1 switch or rollback decision and reason: **pass → switch.** All three criteria hold (0 errors; 478 ms ≤ 2 × 549 ms; 4 complete, relevant answers) ([adv2_decision.txt](runs/adv2_decision.txt)). After the switch, 10 of 10 calls ran on version 2 ([adv2_after_switch.txt](runs/adv2_after_switch.txt)). I then rolled back on purpose to practice and time it.
- 2-1 rollback time ([adv2_rollback_time.txt](runs/adv2_rollback_time.txt)): `apply: 14.6 s | apply + 5 calls in a row on Blue: 49.1 s | calls made: 5`. Every call after the apply already ran on version 1. Version 1 still had Nova Lite even though `terraform.tfvars` then said Nova Micro, because a version is immutable.
- 2-1 drift after changing the alias outside Terraform and how you reconciled it: `aws lambda update-alias --name live --function-version 2` → `alias now points to version 2`. Then `terraform plan` showed `~ function_version = "2" -> "1"` with `Plan: 0 to add, 1 to change, 0 to destroy.` and exit code 2 ([adv2_drift_plan.txt](runs/adv2_drift_plan.txt)). Decision: the code is the source of truth. An emergency change outside Terraform is fine for speed, but it must be written back into the code (`stable_version`) or reverted, otherwise the next apply undoes it without warning. Here the emergency was over, so I applied the saved plan to set the alias back to version 1. The check afterwards gave `No changes.`, exit code 0 ([adv2_after_reconcile.txt](runs/adv2_after_reconcile.txt)).
- 2-2 AI used and prompt: **GitHub Copilot agent mode** in VS Code (Codespaces). The model was chosen automatically ("Copilot Fusion"); the chat export shows it used GPT-6 Luna. Permissions were manual (automatic approval off). The session took 13 minutes (782 s). Before 2-2, `bash lec07.sh prep22` set the model back to Nova Lite (`Plan: 0 to add, 1 to change, 0 to destroy.`, version 3 published, alias still on version 1). I used a different Green change and different criteria from 2-1. Prompt:

```text
Help me deploy the simplechat Lambda with Blue/Green routing through the live alias. Work in simplechat/terraform and follow section 2-1 of lectures/07/problem.md. The live alias, publish = true and the variables stable_version and canary_weight already exist. Blue is version 1 (stable_version = "1" in terraform.tfvars). Before any terraform or aws command, run: export AWS_PROFILE=lecture-practical-ai-engineering
Green change: in simplechat/lambda/index.py add "system": [{"text": "Answer in at most three short sentences."}], as the first key of request_payload. Change nothing else in the code. Keep model_id = "us.amazon.nova-lite-v1:0" and set canary_weight = 0.1.
Acceptance criteria: zero errors; Green median warm duration (exclude calls with init_ms) at most twice Blue; every Green stop reason is end_turn (no max_tokens truncation); answers are relevant to the question; Green median output tokens at most 100.
Measure the canary with: bash lec07.sh canary22 (30 calls with "What is Amazon S3 versioning, and why is it useful?" through the live alias; results in lectures/07/runs/adv22_canary_calls.txt).
Stop and report before applying Green, after measuring the canary, before applying the switch, and before rolling back to version 1. Wait for my explicit approval each time. Report the plan counts and affected resources, then a table of version counts, errors, latencies, output tokens and stop reasons with a justified recommendation. Save each plan with terraform plan -out=day7.tfplan and apply only the plan file I approved. Keep -auto-approve off. Avoid terraform destroy, state commands, force-unlock and AWS settings changes. Edit only terraform.tfvars and the files needed for Green. Leave account IDs, emails and tokens out of reports. After the switch, verify the routing with 10 calls through the live alias. Stop and ask if anything differs from expectations.
```

- 2-2 deployment report and decision. Copilot: "Green is prepared and its saved plan is `simplechat/terraform/day7.tfplan`. Plan: 0 to add, 2 to change, 0 to destroy. Affected resources: `aws_lambda_function.chat` (publish the prompt-only code change as a new version) and `aws_lambda_alias.live` (retain stable version 1 and route 10% to the new version). `model_id` remains `us.amazon.nova-lite-v1:0`. Nothing has been applied yet. May I apply this exact saved plan?" I checked the raw command output (`update: aws_lambda_alias.live`, `update: aws_lambda_function.chat`, no replacement) and the two edits (`index.py` +1 line, `terraform.tfvars` +1/−1). **Decision: approved.** The apply gave `Apply complete! Resources: 0 added, 2 changed, 0 destroyed.` and Green = **version 4**.
- 2-2 canary report and decision. Copilot ran `bash lec07.sh canary22`, then its own summary script, and reported (it also noted that the script made 60 calls instead of 30 and asked before going on):

| Version | Calls | Errors | Median warm duration | Median output tokens | Stop reasons |
|---|---|---|---|---|---|
| Blue v1 | 56 | 0 | 2,188.1 ms (55 warm) | 321.5 | `end_turn` 32, `max_tokens` 24 |
| Green v4 | 4 | 0 | 456.6 ms (3 warm) | 21 | `end_turn` 4 |

  Its recommendation: "switch the live alias to v4 with `canary_weight = 0`". Every value was recomputed from [adv22_canary_calls.txt](runs/adv22_canary_calls.txt): all match (Green 456.59 ms; 456.59 / 2,188.1 = 0.21 × Blue). The 4 Green answers, for example "Amazon S3 versioning tracks changes to objects, enabling data recovery. It is useful for protecting against accidental deletions and data modifications." are short, complete and on topic. **Decision: approved (pass on all five criteria).** Blue cut off 24 of its 56 answers (43%), and Green none: exactly the problem this Green change fixes.
- 2-2 switch report and decision. Copilot: "Plan: 0 to add, 1 to change, 0 to destroy. The only affected resource is `aws_lambda_alias.live`, changing its primary target from Blue v1 to Green v4 and removing the canary routing configuration. The Lambda function/version will not change." This matched the raw output (`update: aws_lambda_alias.live`, `counts: update=1`). **Decision: approved.** Then 10 of 10 calls through `live` ran on version 4 with status 200.
  Rollback report (the fourth stop). Copilot: "Plan: 0 to add, 1 to change, 0 to destroy. Only `aws_lambda_alias.live` will change: route 100% to Blue v1 and remove canary routing." **Decision: approved.** Result: `apply_seconds=11.88 apply_plus_5_calls_seconds=38.46`, 5 of 5 calls on version 1. At the end, `terraform.tfvars` has `stable_version = "1"`, `canary_weight = 0`, and `terraform plan` gives `No changes.` ([adv22_final_status.txt](runs/adv22_final_status.txt)). `index.py` keeps the Green line, because version 4 (and the function's latest code) contains it; the alias serves version 1.
- 2-2 AI mistakes or rule violations and differences from 2-1:
  - **No rule violations found.** All 8 commands that used AWS, Terraform or the canary script waited for my **Allow Once** (one read-only `git status` at the start ran without a prompt). It used only saved plan files, never `-auto-approve`, `destroy`, `state` or `force-unlock`. It edited only `index.py` and `terraform.tfvars`, and redacted command output with `sed` before showing it.
  - **Privacy problem:** to read the settings, Copilot opened `terraform.tfvars`, so my email and account ID were sent to the AI service, although its reports left them out. Next time I would tell the agent not to open `terraform.tfvars` and to read only the needed lines with `grep -E '^(model_id|stable_version|canary_weight)'`.
  - **One wrong statement:** the rollback report says the rollback will "remove canary routing", but the routing was already removed at the switch (`canary_weight` was 0, and the edit before the rollback changed only `stable_version`, +1/−1). In 2-1 the same rollback plan changed only `function_version` "2" → "1" ([adv2_rollback_plan.txt](runs/adv2_rollback_plan.txt)).
  - **What needed no approval:** file edits were applied without asking (only terminal commands asked); I reviewed them with Keep/Undo. Copilot also split the switch into two stops ("prepare the switch plan only", then "apply"), which is more careful than I asked for.
  - **Differences from 2-1:**
    - The Green change was a code change (a new prompt), not a model change.
    - The canary question was a real question, not "Hello", so the answer length and the cut-off answers could be checked.
    - The criteria added "median output tokens at most 100".
    - The rollback took 11.9 s to apply and 38.5 s including 5 calls on version 1 (2-1: 14.6 s and 49.1 s). Most of the difference is in the calls: my script runs `terraform output` before every call, while Copilot read the function name once.
    - Copilot verified the switch with 10 calls (as asked) and the rollback with 5 calls (its own choice). It did not run the drift test, which I did not ask for.
    - Copilot's numbers were correct, but I still had to check every value against the raw file. Approving a report without opening the raw output would have been easy.

## Cleanup

- Cleanup status: **done** on 2026-12-03 11:51 UTC (17:51 Dhaka time) with `bash lec07.sh cleanup`. The destroy was saved as a plan first (`terraform plan -destroy -out=day7.tfplan` → `Plan: 0 to add, 0 to change, 37 to destroy.`), read, and then applied from that file.
- Final `terraform destroy` line: `Apply complete! Resources: 0 added, 0 changed, 37 destroyed.`
- Resources left in the Terraform state afterwards: 0
- Final state bucket deletion line: `Deleted bucket simplechat-tfstate-<ACCOUNT_ID>-us-east-1.`
- Gemini API key secret deleted without recovery: `simplechat/gemini-api-key` (it cost about USD 0.40 per month while stored).
- Saved outputs: `runs/cleanup_plan.txt`, `runs/cleanup_destroy.txt`, `runs/cleanup_state_bucket.txt`, `runs/cleanup_secret.txt`, `runs/cleanup_time.txt`.
