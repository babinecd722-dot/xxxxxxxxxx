#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="$ROOT/out"
IPA_FW="/Users/lume/agent/repos/xxxxxxxxxx/mod-work/ipa_extracted/Payload/YouTube.app/Frameworks"
mkdir -p "$OUT"

DEVICE_SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
SIM_SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
CLANG="$(xcrun --sdk iphoneos -find clang)"
MIN_VER=17.0

build_one() {
  local sdk="$1" out="$2" extra_flags="$3" shim="$4"
  local fw_flags=()
  if [[ -n "$shim" ]]; then
    fw_flags+=("$shim")
  else
    fw_flags+=(-F"$IPA_FW" -framework CydiaSubstrate)
  fi

  "$CLANG" \
    $extra_flags \
    -isysroot "$sdk" \
    -dynamiclib \
    -fobjc-arc \
    -O2 \
    -I"$ROOT" \
    "${fw_flags[@]}" \
    -framework Foundation \
    -install_name "@rpath/YTPBypass.dylib" \
    -o "$out" \
    "$ROOT/YTPBypass.m"
}

SHIM_OUT="$OUT/libsubstrate_shim_sim.a"
"$CLANG" -arch arm64 -target arm64-apple-ios${MIN_VER}-simulator -isysroot "$SIM_SDK" -c "$ROOT/CydiaSubstrateShim.m" -o "$OUT/CydiaSubstrateShim.o"
libtool -static -o "$SHIM_OUT" "$OUT/CydiaSubstrateShim.o"

build_one "$DEVICE_SDK" "$OUT/YTPBypass_device.dylib" "-arch arm64 -target arm64-apple-ios${MIN_VER}" ""
build_one "$SIM_SDK" "$OUT/YTPBypass_sim.dylib" "-arch arm64 -target arm64-apple-ios${MIN_VER}-simulator -DYTPB_DEBUG=1" "$SHIM_OUT"

cp "$OUT/YTPBypass_device.dylib" "$OUT/YTPBypass.dylib"

# Simulator-only substrate framework for repacked sim app bundle.
SHIM_FW="$OUT/CydiaSubstrateSim.framework"
rm -rf "$SHIM_FW"
mkdir -p "$SHIM_FW"
"$CLANG" \
  -arch arm64 \
  -target arm64-apple-ios${MIN_VER}-simulator \
  -isysroot "$SIM_SDK" \
  -dynamiclib \
  -fobjc-arc \
  -O2 \
  -install_name "@rpath/CydiaSubstrate.framework/CydiaSubstrate" \
  -o "$SHIM_FW/CydiaSubstrate" \
  "$ROOT/CydiaSubstrateShim.m" \
  -framework Foundation

/usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string com.saurik.CydiaSubstrate" "$SHIM_FW/Info.plist" 2>/dev/null || true
if [[ ! -f "$SHIM_FW/Info.plist" ]]; then
  cat > "$SHIM_FW/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>CydiaSubstrate</string>
  <key>CFBundleIdentifier</key><string>com.saurik.CydiaSubstrate</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
</dict></plist>
PLIST
fi

echo "Built:"
echo "  $OUT/YTPBypass.dylib (device)"
echo "  $OUT/YTPBypass_sim.dylib (simulator)"
echo "  $SHIM_FW"
otool -l "$OUT/YTPBypass.dylib" | rg -A3 'LC_BUILD_VERSION' | head -12