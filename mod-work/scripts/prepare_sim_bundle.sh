#!/bin/bash
set -euo pipefail
ROOT="/Users/lume/agent/repos/xxxxxxxxxx/mod-work"
SRC="$ROOT/ipa_extracted/Payload/YouTube.app"
DST="$ROOT/sim_bundle/YouTube.app"

rm -rf "$ROOT/sim_bundle"
mkdir -p "$ROOT/sim_bundle/Payload"
ditto "$SRC" "$DST"

"$ROOT/ytp-bypass/build.sh" >/dev/null

SIM_SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
CLANGXX="$(xcrun --sdk iphonesimulator -find clang++)"
WV="$DST/Frameworks/widevine_cdm_secured_ios.framework/widevine_cdm_secured_ios"
"$CLANGXX" -arch arm64 -target arm64-apple-ios17.0-simulator -isysroot "$SIM_SDK" \
  -dynamiclib -O2 -std=c++17 -o "$WV" "$ROOT/ytp-bypass/widevine_stub.cpp" \
  -install_name "@rpath/widevine_cdm_secured_ios.framework/widevine_cdm_secured_ios"

# Simulator: keep YTPlus core only (other injected dylibs crash on this runtime).
for d in DontEatMyContent YouPiP YouQuality YouGroupSettings YTABConfig YTVideoOverlay YouTubeDislikesReturn; do
  rm -f "$DST/Frameworks/${d}.dylib"
done
python3 "$ROOT/scripts/strip_weak_dylibs.py" "$DST/YouTube" \
  DontEatMyContent YouPiP YouQuality YouGroupSettings YTABConfig YTVideoOverlay YouTubeDislikesReturn

cp "$ROOT/ytp-bypass/out/YTPBypass_sim.dylib" "$DST/Frameworks/YTPBypass.dylib"
rm -rf "$DST/Frameworks/CydiaSubstrate.framework"
mkdir -p "$DST/Frameworks/CydiaSubstrate.framework"
cp "$ROOT/ytp-bypass/out/CydiaSubstrateSim.framework/CydiaSubstrate" "$DST/Frameworks/CydiaSubstrate.framework/CydiaSubstrate"
cp "$ROOT/ipa_extracted/Payload/YouTube.app/Frameworks/CydiaSubstrate.framework/Info.plist" "$DST/Frameworks/CydiaSubstrate.framework/Info.plist"

"$ROOT/scripts/patch_iossim_platform.sh" "$DST" 17.0 27.2

codesign -f -s - "$DST/Frameworks/"*.dylib "$DST/Frameworks/CydiaSubstrate.framework/CydiaSubstrate" 2>/dev/null || true
codesign -f -s - --deep "$DST"

echo "Simulator bundle ready: $DST"
otool -l "$DST/YouTube" | rg -A2 'platform' | head -6