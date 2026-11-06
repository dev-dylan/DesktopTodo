#!/bin/bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/dt2do-data-check.XXXXXX")"
trap 'rm -rf "$CHECK_DIR"' EXIT
swiftc "$ROOT_DIR/DT2Do/Models.swift" "$ROOT_DIR/DT2Do/TodoStore.swift" \
  "$ROOT_DIR/script/TaskDataCheck.swift" -o "$CHECK_DIR/TaskDataCheck"
"$CHECK_DIR/TaskDataCheck" "${1:-$ROOT_DIR/script/fixtures/legacy_tasks.json}"
