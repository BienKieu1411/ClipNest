#!/bin/bash
# Build ClipNest.app with swiftc (no Xcode needed). Usage: scripts/build.sh [outdir]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/build}"
APP_NAME="${APP_NAME:-ClipNest}"
BUNDLE_ID="${BUNDLE_ID:-com.clipnest.mac}"
VERSION="${VERSION:-2.0}"
BUILD="${BUILD:-1}"
APP="$OUT/$APP_NAME.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

SOURCES=()
while IFS= read -r f; do SOURCES+=("$f"); done < <(find "$ROOT/HappyCopy" -name '*.swift' | sort)

# The newest CLT SDK (27.x) needs the SwiftUIMacros plugin that only ships with Xcode,
# so prefer an older SDK where @State etc. are plain property wrappers.
SDK="${SDK:-}"
if [ -z "$SDK" ]; then
  for c in MacOSX26.5.sdk MacOSX26.sdk; do
    [ -d "/Library/Developer/CommandLineTools/SDKs/$c" ] && SDK="/Library/Developer/CommandLineTools/SDKs/$c" && break
  done
fi
SDK_ARGS=(); [ -n "$SDK" ] && SDK_ARGS=(-sdk "$SDK")

swiftc -O "${SDK_ARGS[@]}" -swift-version 5 -enable-upcoming-feature MemberImportVisibility -default-isolation MainActor \
  -target arm64-apple-macos14.6 \
  -module-name "$APP_NAME" \
  "${SOURCES[@]}" -o "$APP/Contents/MacOS/$APP_NAME"

ICON_KEY=""
if [ -f "$ROOT/Images/AppIcon.icns" ]; then
  cp "$ROOT/Images/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
  ICON_KEY="<key>CFBundleIconFile</key><string>AppIcon</string>"
fi

cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$APP_NAME</string>
<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
<key>CFBundleName</key><string>$APP_NAME</string>
<key>CFBundleDisplayName</key><string>$APP_NAME</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$BUILD</string>
<key>LSMinimumSystemVersion</key><string>14.6</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>vi</string></array>
$ICON_KEY
</dict></plist>
PL

# Xcode compiles Localizable.xcstrings; without Xcode, emit .strings per language.
python3 -I - "$ROOT/HappyCopy/Localizable.xcstrings" "$APP/Contents/Resources" <<'PY'
import json, os, sys
src, res = sys.argv[1], sys.argv[2]
data = json.load(open(src, encoding="utf-8"))
def esc(s): return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
for lang in ("en", "vi"):
    d = os.path.join(res, lang + ".lproj"); os.makedirs(d, exist_ok=True)
    lines = []
    for key, entry in data["strings"].items():
        if not key: continue
        loc = entry.get("localizations", {}).get(lang, {}).get("stringUnit", {}).get("value")
        if loc is None and lang == "en": loc = key
        if loc is not None: lines.append('"%s" = "%s";' % (esc(key), esc(loc)))
    open(os.path.join(d, "Localizable.strings"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
PY

codesign --force --sign - --entitlements "$ROOT/scripts/ClipNest.entitlements" "$APP" >/dev/null
codesign --verify --deep --strict "$APP"
echo "Built $APP"
