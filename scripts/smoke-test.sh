#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

INFRA_DIR="$ROOT_DIR/infrastructure"

AWS_REGION="${AWS_REGION:-ap-south-1}"

FUNCTION_NAME="$(
    terraform -chdir="$INFRA_DIR" output \
        -raw lambda_function_name
)"

TEST_DIR="$(mktemp -d)"

trap 'rm -rf -- "$TEST_DIR"' EXIT

RESPONSE_FILE="$TEST_DIR/response.json"
METADATA_FILE="$TEST_DIR/metadata.json"

echo "Starting CloudGuard smoke test..."

echo "Checking remediation mode..."

MODE="$(aws lambda get-function-configuration \
    --function-name "$FUNCTION_NAME" \
    --region "$AWS_REGION" \
    --query 'Environment.Variables.REMEDIATION_MODE' \
    --output text)"

if [[ "$MODE" != "MONITOR" ]]; then
    echo "Smoke test requires MONITOR mode."
    exit 1
fi

echo "Invoking Lambda: $FUNCTION_NAME"

aws lambda invoke \
    --function-name "$FUNCTION_NAME" \
    --region "$AWS_REGION" \
    --invocation-type RequestResponse \
    --cli-binary-format raw-in-base64-out \
    --payload '{"source":"smoke-test"}' \
    "$RESPONSE_FILE" > "$METADATA_FILE"

jq -e '
    .StatusCode == 200 and
    (has("FunctionError") | not)
' "$METADATA_FILE" >/dev/null

echo "PASS: Lambda invocation successful"

jq -e '
    .status == "completed" and
    .errors == []
' "$RESPONSE_FILE" >/dev/null

echo "PASS: Application completed without errors"

jq -e '
    .resources |
    has("ec2") and
    has("ebs") and
    has("s3") and
    has("security_groups")
' "$RESPONSE_FILE" >/dev/null

echo "PASS: All monitoring services executed"

jq -e '
    .incidents |
    type == "object" and
    has("detected") and
    has("new_alerts") and
    has("resolved")
' "$RESPONSE_FILE" >/dev/null

echo "PASS: Incident processing verified"

jq -e '
    .remediation |
    type == "object" and
    .mode == "MONITOR" and
    .failed == 0 and
    .applied == 0
' "$RESPONSE_FILE" >/dev/null

echo "PASS: Remediation operating safely"

jq -e '
    .observability.metrics.status == "SUCCESS" and
    .observability.metrics.published == 10
' "$RESPONSE_FILE" >/dev/null

echo "PASS: All 10 custom metrics published"

jq -e '
    .observability.audit.status == "SUCCESS"
' "$RESPONSE_FILE" >/dev/null

echo "PASS: Audit processing successful"

jq '{
    status,
    source,
    incidents,
    remediation,
    observability,
    errors
}' "$RESPONSE_FILE"

echo "CloudGuard smoke test completed successfully."
