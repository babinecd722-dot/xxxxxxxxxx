#!/bin/bash
set -euo pipefail
# Repoints LC_BUILD_VERSION platform ios -> iossim so installd accepts device-only arm64 on CoreSimulator.
APP="${1:?Usage: patch_iossim_platform.sh /path/YouTube.app}"
MINOS="${2:-17.0}"
SDK_VER="${3:-27.2}"

should_skip() {
  local f="$1"
  case "$f" in
    *widevine_cdm_secured_ios*) return 0 ;;
    *YTPBypass.dylib) return 0 ;;
    *CydiaSubstrate.framework/CydiaSubstrate) return 0 ;;
  esac
  return 1
}

patch_macho() {
  local f="$1"
  local tmp="${f}.iossim"
  if should_skip "$f"; then
    return 0
  fi
  if ! file "$f" | rg -q 'Mach-O'; then
    return 0
  fi
  if otool -l "$f" 2>/dev/null | rg -q 'platform\s+7'; then
    return 0
  fi
  if ! xcrun vtool -set-build-version iossim "$MINOS" "$SDK_VER" -replace -output "$tmp" "$f" 2>/dev/null; then
    echo "skip (vtool failed): $f"
    return 0
  fi
  mv "$tmp" "$f"
  echo "patched iossim: $f"
}

export -f patch_macho
export MINOS SDK_VER

while IFS= read -r -d '' f; do
  patch_macho "$f"
done < <(find "$APP" -type f \( -perm +111 -o -name '*.dylib' -o -name '*.framework' \) -print0 2>/dev/null)

# All Mach-O under Frameworks (framework binaries may not be +x in zip extract)
while IFS= read -r f; do
  patch_macho "$f"
done < <(find "$APP/Frameworks" -type f \( -name '*.dylib' -o -path '*.framework/*' ! -name 'Info.plist' ! -name '*.plist' ! -name '*.car' \) 2>/dev/null)

patch_macho "$APP/YouTube"

# Plug-ins / extensions if any
find "$APP" -name '*.appex' -o -name '*.framework' | while read -r bundle; do
  exe="$bundle/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$bundle/Info.plist" 2>/dev/null || true)"
  [[ -f "$exe" ]] && patch_macho "$exe"
done

echo "Done patching bundle: $APP"