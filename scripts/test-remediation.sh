#!/usr/bin/env bash

set -euo pipefail

# ========================================
# 1. CONFIGURATION
# ========================================

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

INFRA_DIR="$ROOT_DIR/infrastructure"

REGION="ap-south-1"

export AWS_PAGER=""

TEST_DIR="$(mktemp -d)"

TEST_BUCKET=""
TEST_SG=""
CHANGED=0

ACCOUNT_ID=$(aws sts get-caller-identity \
    --query Account \
    --output text)

FUNCTION_NAME=$(terraform -chdir="$INFRA_DIR" \
    output -raw lambda_function_name)

SCHEDULE_NAME=$(terraform -chdir="$INFRA_DIR" \
    output -raw scheduler_name)

SCHEDULE_GROUP=$(terraform -chdir="$INFRA_DIR" \
    output -raw scheduler_group_name)

# ========================================
# 2. HELPER FUNCTIONS
# ========================================

log() {
    echo "[INFO] $*"
}

pass() {
    echo "[PASS] $*"
}

fail() {
    echo "[FAIL] $*" >&2
    exit 1
}

tf() {
    terraform -chdir="$INFRA_DIR" "$@"
}

aws_cli() {
    aws --region "$REGION" "$@"
}

# ========================================
# 3. TERRAFORM MODE MANAGEMENT
# ========================================

apply_mode() {

    local mode="$1"
    local buckets="$2"
    local groups="$3"
    local enabled="$4"

    log "Configuring mode: $mode"

    tf plan \
        -input=false \
        -lock-timeout=60s \
        -var="remediation_mode=$mode" \
        -var="scheduler_enabled=$enabled" \
        -var="remediation_allowed_buckets=$buckets" \
        -var="remediation_allowed_security_groups=$groups" \
        -out="$TEST_DIR/tfplan" || return 1

    # Reject unrelated infrastructure changes.
    tf show -json "$TEST_DIR/tfplan" | jq -e '
      [
        .resource_changes[]?
        | select(.change.actions != ["no-op"])
        | select(.mode == "managed")
        | select(
            (
              .address ==
                "module.cloudguard_lambda.aws_lambda_function.this"
              and .change.actions == ["update"]
            ) or (
              .address ==
                "module.cloudguard_scheduler.aws_scheduler_schedule.this"
              and .change.actions == ["update"]
            ) or (
              .address ==
                "module.lambda_iam.aws_iam_role_policy.inline[\"RestrictedRemediation\"]"
              and (
                .change.actions == ["create"] or
                .change.actions == ["delete"] or
                .change.actions == ["update"]
              )
            ) | not
          )
      ] | length == 0
    ' >/dev/null || return 1

    tf apply -input=false "$TEST_DIR/tfplan" || return 1

    aws_cli lambda wait function-updated \
        --function-name "$FUNCTION_NAME" || return 1
}

# ========================================
# 4. AUTOMATIC CLEANUP
# ========================================

cleanup() {

    local result=$?
    local cleanup_failed=0

    trap - EXIT
    set +e

    log "Starting cleanup..."

    if [[ "$CHANGED" == "1" ]]; then

        apply_mode "MONITOR" "[]" "[]" "false"

        if [[ $? != 0 ]]; then
            echo "WARNING: Failed to restore MONITOR mode."
            echo "Keep Scheduler disabled and review Terraform."
            echo "Test bucket: $TEST_BUCKET"
            echo "Test security group: $TEST_SG"
            echo "Diagnostic files: $TEST_DIR"
            exit 1
        fi

    fi

    if [[ -n "$TEST_SG" ]]; then
        aws_cli ec2 delete-security-group \
            --group-id "$TEST_SG" || cleanup_failed=1
    fi

    if [[ -n "$TEST_BUCKET" ]]; then
        aws_cli s3api delete-bucket \
            --bucket "$TEST_BUCKET" \
            --expected-bucket-owner "$ACCOUNT_ID" \
            || cleanup_failed=1
    fi

    if [[ "$cleanup_failed" == "0" &&
          "$CHANGED" == "1" ]]; then

        apply_mode "MONITOR" "[]" "[]" \
            "$ORIGINAL_SCHEDULER" || cleanup_failed=1

    fi

    if [[ "$cleanup_failed" == "1" ]]; then
        echo "WARNING: Cleanup incomplete."
        echo "Test bucket: $TEST_BUCKET"
        echo "Test security group: $TEST_SG"
        echo "Diagnostic files: $TEST_DIR"
        exit 1
    fi

    if [[ "$result" == "0" ]]; then
        rm -rf -- "$TEST_DIR"
        pass "Cleanup completed successfully"
    else
        echo "Test failed. Diagnostic files: $TEST_DIR"
    fi

    exit "$result"
}

# ========================================
# 5. PRE-FLIGHT SAFETY CHECKS
# ========================================

MODE=$(aws_cli lambda get-function-configuration \
    --function-name "$FUNCTION_NAME" \
    --query 'Environment.Variables.REMEDIATION_MODE' \
    --output text)

[[ "$MODE" == "MONITOR" ]] \
    || fail "Initial Lambda mode must be MONITOR"

SCHEDULER_STATE=$(aws_cli scheduler get-schedule \
    --name "$SCHEDULE_NAME" \
    --group-name "$SCHEDULE_GROUP" \
    --query State \
    --output text)

if [[ "$SCHEDULER_STATE" == "ENABLED" ]]; then
    ORIGINAL_SCHEDULER="true"
else
    ORIGINAL_SCHEDULER="false"
fi

log "Checking Terraform consistency"

tf plan \
    -input=false \
    -detailed-exitcode \
    -lock-timeout=60s \
    -var="remediation_mode=MONITOR" \
    -var="remediation_allowed_buckets=[]" \
    -var="remediation_allowed_security_groups=[]" \
    -var="scheduler_enabled=$ORIGINAL_SCHEDULER" \
    || fail "Infrastructure must have no pending changes"

echo
echo "AWS account: $ACCOUNT_ID"
echo "Lambda: $FUNCTION_NAME"
echo "Region: $REGION"
echo
echo "This test creates temporary AWS resources"
echo "and applies restricted remediation permissions."

read -r -p "Type YES to continue: " CONFIRM

[[ "$CONFIRM" == "YES" ]] \
    || fail "Test cancelled"

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

CHANGED=1

apply_mode "MONITOR" "[]" "[]" "false"

# Allow any previously started invocation to finish.
sleep 65

pass "Scheduler disabled"

# ========================================
# 6. CREATE TEST S3 BUCKET
# ========================================

SUFFIX="$(date +%s)-$RANDOM"

BUCKET_NAME="cloudguard-test-${ACCOUNT_ID}-${SUFFIX}"

aws_cli s3api create-bucket \
    --bucket "$BUCKET_NAME" \
    --create-bucket-configuration \
    LocationConstraint="$REGION"

TEST_BUCKET="$BUCKET_NAME"

aws_cli s3api put-bucket-tagging \
    --bucket "$TEST_BUCKET" \
    --expected-bucket-owner "$ACCOUNT_ID" \
    --tagging \
    'TagSet=[{Key=CloudGuard:AutoRemediate,Value=true}]'

aws_cli s3api put-public-access-block \
    --bucket "$TEST_BUCKET" \
    --expected-bucket-owner "$ACCOUNT_ID" \
    --public-access-block-configuration \
    'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=false,RestrictPublicBuckets=true'

pass "Isolated S3 test bucket created"

# ========================================
# 7. CREATE TEST SECURITY GROUP
# ========================================

VPC_ID="${TEST_VPC_ID:-}"

if [[ -z "$VPC_ID" ]]; then

    VPC_ID=$(aws_cli ec2 describe-vpcs \
        --filters Name=is-default,Values=true \
        --query 'Vpcs[0].VpcId' \
        --output text)

fi

[[ -n "$VPC_ID" && "$VPC_ID" != "None" ]] \
    || fail "No test VPC available. Set TEST_VPC_ID."

TEST_SG=$(aws_cli ec2 create-security-group \
    --group-name "cloudguard-test-${SUFFIX}" \
    --description "Temporary CloudGuard remediation test" \
    --vpc-id "$VPC_ID" \
    --query GroupId \
    --output text)

aws_cli ec2 create-tags \
    --resources "$TEST_SG" \
    --tags Key=CloudGuard:AutoRemediate,Value=true

# Never attach this security group to an instance.

ATTACHED=$(aws_cli ec2 describe-network-interfaces \
    --filters "Name=group-id,Values=$TEST_SG" \
    --query 'length(NetworkInterfaces)' \
    --output text)

[[ "$ATTACHED" == "0" ]] \
    || fail "Test security group is attached"

aws_cli ec2 authorize-security-group-ingress \
    --group-id "$TEST_SG" \
    --protocol tcp \
    --port 22 \
    --cidr 0.0.0.0/0

pass "Unattached test security group created"

# ========================================
# 8. INVOCATION HELPER
# ========================================

invoke_lambda() {

    local stage="$1"

    aws_cli lambda invoke \
        --function-name "$FUNCTION_NAME" \
        --invocation-type RequestResponse \
        --cli-binary-format raw-in-base64-out \
        --payload '{"source":"remediation-test"}' \
        "$TEST_DIR/$stage.json" \
        > "$TEST_DIR/$stage-metadata.json"

    jq -e '
        .StatusCode == 200 and
        (has("FunctionError") | not)
    ' "$TEST_DIR/$stage-metadata.json" >/dev/null

    jq '{
        status,
        incidents,
        remediation,
        observability,
        errors
    }' "$TEST_DIR/$stage.json"

    jq -e '
        .status == "completed" and
        .errors == []
    ' "$TEST_DIR/$stage.json" >/dev/null
}

# ========================================
# 9. RESOURCE VERIFICATION HELPERS
# ========================================

check_s3() {

    aws_cli s3api get-public-access-block \
        --bucket "$TEST_BUCKET" \
        --expected-bucket-owner "$ACCOUNT_ID"
}

check_sg() {

    aws_cli ec2 describe-security-group-rules \
        --filters "Name=group-id,Values=$TEST_SG" \
        --output json
}

BUCKET_ALLOWLIST=$(jq -cn \
    --arg bucket "$TEST_BUCKET" '[$bucket]')

SG_ALLOWLIST=$(jq -cn \
    --arg sg "$TEST_SG" '[$sg]')

# ========================================
# 10. DRY_RUN TEST
# ========================================

log "Starting DRY_RUN test"

apply_mode \
    "DRY_RUN" \
    "$BUCKET_ALLOWLIST" \
    "$SG_ALLOWLIST" \
    "false"

invoke_lambda "dry-run"

jq -e '
    .remediation.mode == "DRY_RUN" and
    .remediation.applied == 0 and
    .remediation.failed == 0
' "$TEST_DIR/dry-run.json" >/dev/null

check_s3 | jq -e '
    .PublicAccessBlockConfiguration.BlockPublicPolicy
    == false
' >/dev/null

check_sg | jq -e '
    [
      .SecurityGroupRules[]
      | select(
          .IsEgress == false and
          .IpProtocol == "tcp" and
          .FromPort == 22 and
          .ToPort == 22 and
          .CidrIpv4 == "0.0.0.0/0"
        )
    ] | length == 1
' >/dev/null

pass "DRY_RUN did not modify S3"
pass "DRY_RUN did not modify Security Group"

# ========================================
# 11. AUTO_REMEDIATE TEST
# ========================================

log "Enabling restricted auto-remediation"

apply_mode \
    "AUTO_REMEDIATE" \
    "$BUCKET_ALLOWLIST" \
    "$SG_ALLOWLIST" \
    "false"

# Allow IAM permission propagation.
sleep 15

invoke_lambda "auto-remediate"

jq -e '
    .remediation.mode == "AUTO_REMEDIATE" and
    .remediation.applied == 2 and
    .remediation.failed == 0
' "$TEST_DIR/auto-remediate.json" >/dev/null

# ========================================
# 12. VERIFY ACTUAL S3 REMEDIATION
# ========================================

check_s3 | jq -e '
    .PublicAccessBlockConfiguration |
    .BlockPublicAcls == true and
    .IgnorePublicAcls == true and
    .BlockPublicPolicy == true and
    .RestrictPublicBuckets == true
' >/dev/null

pass "S3 Block Public Access successfully enabled"

# ========================================
# 13. VERIFY SECURITY GROUP REMEDIATION
# ========================================

check_sg | jq -e '
    [
      .SecurityGroupRules[]
      | select(.IsEgress == false)
    ] | length == 0
' >/dev/null

pass "Public SSH ingress successfully revoked"

# ========================================
# 14. VERIFY OBSERVABILITY
# ========================================

jq -e '
    .observability.audit.status == "SUCCESS" and
    .observability.metrics.status == "SUCCESS"
' "$TEST_DIR/auto-remediate.json" >/dev/null

pass "Audit processing successful"
pass "CloudWatch metric publication successful"

# ========================================
# 15. VERIFY INCIDENT RESOLUTION
# ========================================

invoke_lambda "resolution"

jq -e '
    .incidents.resolved >= 2 and
    .remediation.applied == 0
' "$TEST_DIR/resolution.json" >/dev/null

pass "Remediated incidents resolved"
pass "No repeated remediation required"

# ========================================
# 16. FINAL RESULT
# ========================================

echo
echo "========================================"
echo " CloudGuard Auto-Remediation Test PASSED"
echo "========================================"
echo " DRY_RUN             : PASS"
echo " S3 Remediation      : PASS"
echo " SG Remediation      : PASS"
echo " Audit Processing    : PASS"
echo " CloudWatch Metrics  : PASS"
echo " Incident Resolution : PASS"
echo "========================================"

# EXIT trap automatically performs cleanup.
