#!/bin/bash
# Compile logic sources + Tests/*.swift into one runner and execute it. No Xcode/XCTest needed.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${TMPDIR:-/tmp}/clipnest-tests"; mkdir -p "$OUT"
SDK_ARGS=()
for c in MacOSX26.5.sdk MacOSX26.sdk; do
  [ -d "/Library/Developer/CommandLineTools/SDKs/$c" ] && SDK_ARGS=(-sdk "/Library/Developer/CommandLineTools/SDKs/$c") && break
done
LOGIC=()
for f in Services/CaptureFilter.swift Services/ClipboardStore.swift Models/ClipboardItem.swift Models/HotKeyCombo.swift Models/RecordingPause.swift Models/Snippet.swift Services/SnippetStore.swift Models/PasteStack.swift Services/HistoryArchive.swift Helpers/SearchFolding.swift Helpers/TextTransform.swift Helpers/JoinSeparator.swift; do
  [ -f "$ROOT/HappyCopy/$f" ] && LOGIC+=("$ROOT/HappyCopy/$f")
done
swiftc -swift-version 5 -default-isolation MainActor -enable-upcoming-feature MemberImportVisibility "${SDK_ARGS[@]}" -target arm64-apple-macos14.6 \
  "${LOGIC[@]}" "$ROOT"/Tests/*.swift -o "$OUT/runner"
"$OUT/runner"
