#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

INFRA_DIR="$ROOT_DIR/infrastructure"
SRC_DIR="$ROOT_DIR/src"

echo "Starting CloudGuard validation..."

for command in terraform python3 aws jq; do

    if ! command -v "$command" >/dev/null 2>&1; then
        echo "Required command missing: $command"
        exit 1
    fi

done

echo "[1/4] Checking Terraform formatting"

terraform -chdir="$INFRA_DIR" fmt -check -recursive

echo "[2/4] Initializing Terraform"

terraform -chdir="$INFRA_DIR" init \
    -backend=false \
    -input=false

echo "[3/4] Validating Terraform configuration"

terraform -chdir="$INFRA_DIR" validate

echo "[4/4] Checking Python syntax"

python3 -m compileall -q "$SRC_DIR"

echo "CloudGuard validation completed successfully."
