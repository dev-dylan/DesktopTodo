#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/dt2do-window-check.XXXXXX")"
trap 'rm -rf "$CHECK_DIR"' EXIT

# 只在内置屏幕检查真实窗口，不读取或写入任务；没有内置屏幕时跳过，不回退外接屏。
python3 - "$ROOT_DIR" "$CHECK_DIR" <<'PY'
from pathlib import Path
import sys
root, output = map(Path, sys.argv[1:])
source = (root / 'DT2Do/DT2DoMacApp.swift').read_text()
(output / 'WindowClasses.swift').write_text(
    'import AppKit\nimport Combine\nimport QuartzCore\n' + source[source.index('class DesktopEditingState:'):])
(output / 'AppDelegate.swift').write_text(
    'import SwiftUI\nimport AppKit\nimport Carbon\nimport Combine\nimport QuartzCore\n' + source[source.index('class AppDelegate:'):])
PY
swiftc "$CHECK_DIR/WindowClasses.swift" "$ROOT_DIR/script/WindowPlacementCheck.swift" -o "$CHECK_DIR/WindowPlacementCheck"
"$CHECK_DIR/WindowPlacementCheck"
UI_SOURCES=()
for source in "$ROOT_DIR"/DT2Do/*.swift; do
  case "$(basename "$source")" in
    DT2DoMacApp.swift|TodoStore.swift) ;;
    *) UI_SOURCES+=("$source") ;;
  esac
done
swiftc "$CHECK_DIR/AppDelegate.swift" "$ROOT_DIR/script/HostingLayoutCheck.swift" \
  "${UI_SOURCES[@]}" -o "$CHECK_DIR/HostingLayoutCheck"
"$CHECK_DIR/HostingLayoutCheck"
