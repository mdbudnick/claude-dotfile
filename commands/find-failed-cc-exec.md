# Find Creative Classification Execution

Locate a Step Function execution in `proxima-creative-classification-prod` by `brandId` + `assetId`. Reports status, timing, ARN, and (if failed) the failing state + error.

**Usage**: `/find-failed-cc-exec <brandId> <assetId>`

## Pre-computation

```bash
ARGS=($ARGS)
BRAND_ID="${ARGS[0]}"
ASSET_ID="${ARGS[1]}"
STATE_MACHINE_ARN="arn:aws:states:us-east-1:833088119929:stateMachine:proxima-creative-classification-prod"

if [[ -z "$BRAND_ID" || -z "$ASSET_ID" ]]; then
  echo "ERROR: usage: /find-failed-cc-exec <brandId> <assetId>"
fi

# SSO check — refresh if expired
aws sts get-caller-identity --profile proximaprod --region us-east-1 >/dev/null 2>&1
SSO_OK=$?
```

**Args**: brandId=`{{BRAND_ID}}` assetId=`{{ASSET_ID}}`
**SSO status**: `{{SSO_OK}}` (0 = valid, non-zero = run `ssoprod`)

## Context

- State machine ARN: `arn:aws:states:us-east-1:833088119929:stateMachine:proxima-creative-classification-prod`
- AWS profile: `proximaprod` (run `ssoprod` if session expired)
- Retention: 90 days (Standard state machine)
- `describe-execution` throttles ~25 rps; `-P 20` safe
- State flow: `CheckDuplicate → CreatePendingRecord → CheckAssetType → (SubmitTranscriptionJob →) RunLLMClassification`

Execution input shape:
```json
{
  "assetId": 123,
  "brandId": "abc",
  "assetType": "image | video",
  "s3Bucket": "proxima-meta-creative-assets-prod",
  "s3Key": "...",
  "brandOverview": "...",
  "adBodyText": "...",
  "forceRerun": false,
  "countOnCompletion": true
}
```

## Process

Delegate the search to a subagent to keep the main context clean. Pass `BRAND_ID` and `ASSET_ID` in the agent prompt and instruct it to follow the steps below verbatim.

### Step 1 — List executions

```bash
AWS_PROFILE=proximaprod aws stepfunctions list-executions \
  --state-machine-arn "$STATE_MACHINE_ARN" \
  --max-results 1000 --region us-east-1 --output json \
  > /tmp/cc_execs.json
```

Paginate via `--next-token` if `.nextToken` is present in the response. Append results until exhausted or a match is found.

Optional narrowing (use only when warranted):
- `--status-filter FAILED` (or `SUCCEEDED`, `RUNNING`, `TIMED_OUT`, `ABORTED`) if status known
- Approximate time window: the response includes `startDate` (America/New_York offset) — stop paginating once older than window

### Step 2 — Describe each candidate in parallel

`list-executions` does NOT return input. Must `describe-execution` per ARN.

```bash
jq -r '.executions[].executionArn' /tmp/cc_execs.json > /tmp/cc_arns.txt
mkdir -p /tmp/cc_sf_desc
cat /tmp/cc_arns.txt | xargs -P 20 -I {} sh -c '
  arn="$1"; name=$(echo "$arn" | awk -F: "{print $NF}")
  AWS_PROFILE=proximaprod aws stepfunctions describe-execution \
    --execution-arn "$arn" --region us-east-1 --output json \
    > "/tmp/cc_sf_desc/$name.json" 2>/dev/null
' _ {}
```

### Step 3 — Match on input

```bash
BRAND="$BRAND_ID" ASSET="$ASSET_ID" python3 <<'EOF'
import json, glob, os
BRAND = os.environ["BRAND"]
ASSET = int(os.environ["ASSET"])
for f in glob.glob('/tmp/cc_sf_desc/*.json'):
    d = json.load(open(f))
    inp = json.loads(d.get('input', '{}'))
    if inp.get('brandId') == BRAND and inp.get('assetId') == ASSET:
        print(d['status'], d['startDate'], d.get('stopDate'))
        print(d['executionArn'])
EOF
```

### Step 4 — Inspect history if failed

```bash
AWS_PROFILE=proximaprod aws stepfunctions get-execution-history \
  --execution-arn <ARN> --region us-east-1 --output json
```

Look for events of type `TaskFailed`, `LambdaFunctionFailed`, `ExecutionFailed`. Report the failing state name + error message + cause.

## Output

Report:
- Execution ARN
- Status, startDate, stopDate, duration
- Asset type + s3Key (from input)
- If failed: failing state, error type, error message, root-cause hypothesis
- If multiple matches: list all

## Future shortcut

Once custom execution names ship (format `brandId-assetId-timestampMs`), skip the describe sweep:

```bash
AWS_PROFILE=proximaprod aws stepfunctions list-executions \
  --state-machine-arn "$STATE_MACHINE_ARN" \
  --max-results 1000 --region us-east-1 --output json \
  | jq --arg prefix "${BRAND_ID}-${ASSET_ID}-" '.executions[] | select(.name | startswith($prefix))'
```

Name-prefix match is O(list), not O(list × describe). Update this command when the naming change lands.