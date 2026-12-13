#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
SDK=$(xcrun --sdk macosx --show-sdk-path)
# Compile the actual report implementation, without the app's view hierarchy.
sed -n '/^enum PotentialReport {/,$p' "$ROOT/Source/Views/ContentView.swift" > "$OUT/report-body.swift"
{ echo 'import UIKit'; cat "$OUT/report-body.swift"; } > "$OUT/PotentialReport.swift"
xcrun swiftc -target arm64-apple-ios17.0-macabi -sdk "$SDK" \
 -module-cache-path "$OUT/cache" \
 -Fsystem "$SDK/System/iOSSupport/System/Library/Frameworks" \
 -Xcc -isystem -Xcc "$SDK/System/iOSSupport/usr/include" \
 "$ROOT/Source/Models/Student.swift" "$OUT/PotentialReport.swift" "$ROOT/Tests/ReportChecks.swift" -o "$OUT/checks"
"$OUT/checks" "$OUT"
