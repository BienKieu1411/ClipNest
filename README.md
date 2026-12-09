<div align="center">

<img src="./Images/ClipNest.png" width="120" alt="ClipNest logo">
<br></br>

[![Platform](https://img.shields.io/badge/platform-macOS-green)](https://www.apple.com/macos) [![Swift](https://img.shields.io/badge/Swift-5-orange)](https://swift.org) ![Version](https://img.shields.io/badge/version-2.0-blue)

</div>

## Overview

ClipNest is a lightweight, native macOS clipboard manager that lives in your menu bar. It keeps a history of what you copy (text, links and images) and lets you bring any item back with a shortcut and a few keystrokes.

ClipNest is a personal fork of [HappyCopy](https://github.com/nhhoang4075/happycopy) by Nguyen Huy Hoang (the upstream repository has no license file, so this fork is for personal use).

## Features

- **Clipboard history** for text, URLs and images, with type detection and a built-in search.
- **Global shortcut** (default ⇧⌘V, configurable) opens the history from any app.
- **Keyboard first**: type to search, ↑/↓ to move, Return to copy, ⌘1–⌘9 to pick an item, ⌘P to pin, ⌘⌫ to delete, Esc to close.
- **Pins**: keep important items on top; pinned items are never auto-deleted or trimmed.
- **Duplicates merge**: copying the same thing again moves it to the top.
- **Private by default**: copies marked as concealed by password managers are never recorded, and you can ignore whole apps.
- **Direct paste** (optional): paste the chosen item straight into the previous app. Needs Accessibility permission.
- **Source app** shown on every item, with a filter by app.
- **Recording controls**: pause for 5/30/60 minutes or until resumed, ignore just the next copy, clear the last 5/15/60 minutes, clear history on quit.
- **Recording rules**: record everything except listed apps, or only listed apps; regex of text to never record; choose text/links/images; ignore Universal Clipboard; longest text kept.
- **Accent-insensitive search**, including Vietnamese (`dang nhap` finds `Đăng nhập`).
- **Text transforms** (right-click a row): trim, case, JSON format/minify, URL/Base64 encode/decode, remove tracking parameters, sort/dedupe lines.
- **Snippets** with `{date}` `{time}` `{datetime}` `{clipboard}` `{uuid}` placeholders, stored separately from history.
- **Multi-select** (⌘S or the check circle): copy several items joined by new line, space or comma.
- **Paste Stack**: select items, press Start stack, then press ⌃⌘V (configurable) to paste them one by one; the menu-bar icon shows how many are left.
- **Backup**: export/import history as a `.clipnest` file, optionally encrypted with a passphrase.
- **Fast and light**: history is stored as a small JSON file, images live in separate files with cached thumbnails, and search never decodes images.
- **Configurable storage**: maximum items and auto-delete period; launch at login; notifications when nearly full.
- **English and Vietnamese**.

## Requirements

- macOS 14.6 or later

## Build

With Xcode: open `HappyCopy.xcodeproj` and run (⌘R).

Without Xcode (Command Line Tools only):

```bash
scripts/build.sh          # produces build/ClipNest.app (ad-hoc signed)
scripts/test.sh           # runs the logic tests
```

Because the app is ad-hoc signed, macOS may ask you to allow it the first time, and the Accessibility permission for direct paste must be granted again after each rebuild.

## Usage

1. Click the clipboard icon in the menu bar, or press the shortcut (⇧⌘V).
2. Type to filter, use ↑/↓, press Return or click an item to copy it back.
3. Hover an item to pin, preview (images) or delete it.
4. Open Settings (gear icon) to change the shortcut, storage limits, direct paste and ignored apps.

## Privacy

ClipNest stores everything locally on your Mac, inside the app sandbox. It makes no network connections and sends no data anywhere.
