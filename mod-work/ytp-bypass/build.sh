#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
IPA_FW="/Users/lume/agent/repos/xxxxxxxxxx/mod-work/ipa_extracted/Payload/YouTube.app/Frameworks"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
CLANG="$(xcrun --sdk iphoneos -find clang)"
SUBSTRATE_FW="$IPA_FW/CydiaSubstrate.framework"

mkdir -p "$ROOT/out"

"$CLANG" \
  -arch arm64 \
  -isysroot "$SDK" \
  -miphoneos-version-min=17.0 \
  -dynamiclib \
  -fobjc-arc \
  -O2 \
  -I"$ROOT" \
  -F"$IPA_FW" \
  -framework Foundation \
  -framework CydiaSubstrate \
  -install_name "@rpath/YTPBypass.dylib" \
  -o "$ROOT/out/YTPBypass.dylib" \
  "$ROOT/YTPBypass.m"

echo "Built $ROOT/out/YTPBypass.dylib"
otool -L "$ROOT/out/YTPBypass.dylib"