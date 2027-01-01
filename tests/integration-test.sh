#!/usr/bin/env bash
source "$(dirname "$0")/../scripts/common.sh"
load
scripts/health-check.sh >/dev/null
export WEB MATRIX PORT
python3 tests/api.py "${1:-}"
