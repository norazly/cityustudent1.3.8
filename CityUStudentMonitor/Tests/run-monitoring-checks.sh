#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
xcrun swiftc "$ROOT/Source/Models/Student.swift" "$ROOT/Source/Models/ExcelRoster.swift" "$ROOT/Source/ViewModels/StudentStore.swift" "$ROOT/Tests/MonitoringChecks.swift" -o "$OUT/checks"
"$OUT/checks" "$ROOT"
