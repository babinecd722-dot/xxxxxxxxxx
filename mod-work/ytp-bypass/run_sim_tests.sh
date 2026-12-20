#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
"$ROOT/build.sh" >/dev/null

SIM_SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
CC="$(xcrun --sdk iphonesimulator -find clang)"
OUT="$ROOT/out/sim-harness"
mkdir -p "$OUT"

"$CC" -arch arm64 -target arm64-apple-ios17.0-simulator -isysroot "$SIM_SDK" \
  -fobjc-arc -O2 -o "$OUT/pm_stubs.o" -c "$ROOT/sim-harness/ParentalManager.m"
"$CC" -arch arm64 -target arm64-apple-ios17.0-simulator -isysroot "$SIM_SDK" \
  -fobjc-arc -O2 -o "$OUT/harness" "$ROOT/sim-harness/main.m" "$OUT/pm_stubs.o" \
  -framework Foundation

UDID="${SIM_UDID:-9C97C980-DAD3-41AB-B4DE-0B8E5A081795}"
xcrun simctl boot "$UDID" 2>/dev/null || true
# Run inside CoreSimulator runtime (host cannot execute ios-simulator Mach-O directly).
xcrun simctl spawn "$UDID" "$OUT/harness" "$ROOT/out/YTPBypass_sim.dylib"
echo "sim-harness: exit 0"