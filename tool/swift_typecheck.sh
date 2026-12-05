#!/usr/bin/env bash
# Copyright 2026 The cupertino_ui_alt Authors
# Use of this source code is governed by a BSD-style license that can be
# found in the LICENSE file.
#
# Typechecks the plugin's Swift against the real Flutter engine frameworks,
# without building the example app.
#
# `flutter build` is the authority, but it is minutes long and it rebuilds the
# Dart and links the whole app to tell you that one Swift property name is
# wrong. This resolves every type in ios/Classes and macos/Classes — the
# generated Pigeon code, UIKit, AppKit and the engine's own headers included —
# in a few seconds, which is what you want while migrating a control.
#
# It does not codegen, link, or run anything.

set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$PWD"
ENGINE="$ROOT/.fvm/flutter_sdk/bin/cache/artifacts/engine"

ios_fw="$ENGINE/ios/Flutter.xcframework/ios-arm64"
macos_fw="$ENGINE/darwin-x64/FlutterMacOS.xcframework/macos-arm64_x86_64"
[ -d "$ios_fw" ] || { echo "no iOS engine framework at $ios_fw" >&2; exit 1; }
[ -d "$macos_fw" ] || { echo "no macOS engine framework at $macos_fw" >&2; exit 1; }

# The deployment targets the podspecs declare.
ios_target=$(sed -n "s/.*ios, '\([0-9.]*\)'.*/\1/p" ios/cupertino_ui_alt.podspec | head -1)
macos_target=$(sed -n "s/.*osx, '\([0-9.]*\)'.*/\1/p" macos/cupertino_ui_alt.podspec | head -1)
: "${ios_target:=13.0}" "${macos_target:=10.15}"

status=0

echo "iOS (arm64-apple-ios$ios_target)"
if ! xcrun --sdk iphoneos swiftc -typecheck \
  -target "arm64-apple-ios$ios_target" \
  -F "$ios_fw" \
  $(find ios/Classes -name '*.swift') 2>&1 | sed 's/^/  /'; then
  status=1
fi

echo "macOS (arm64-apple-macos$macos_target)"
if ! xcrun --sdk macosx swiftc -typecheck \
  -target "arm64-apple-macos$macos_target" \
  -F "$macos_fw" \
  $(find macos/Classes -name '*.swift') 2>&1 | sed 's/^/  /'; then
  status=1
fi

[ "$status" = 0 ] && echo "both platforms typecheck"
exit "$status"
