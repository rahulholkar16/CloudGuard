#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

INFRA_DIR="$ROOT_DIR/infrastructure"

echo "Checking Terraform infrastructure consistency..."

terraform -chdir="$INFRA_DIR" init -input=false

PLAN_EXIT_CODE=0

terraform -chdir="$INFRA_DIR" plan \
    -detailed-exitcode \
    -input=false \
    -lock-timeout=60s \
    -no-color || PLAN_EXIT_CODE=$?

case "$PLAN_EXIT_CODE" in

    0)
        echo "SUCCESS: Infrastructure is consistent."
        exit 0
        ;;

    1)
        echo "ERROR: Terraform plan failed."
        exit 1
        ;;

    2)
        echo "WARNING: Infrastructure changes detected."
        exit 2
        ;;

    *)
        echo "ERROR: Unexpected Terraform exit code."
        exit 1
        ;;

esac
