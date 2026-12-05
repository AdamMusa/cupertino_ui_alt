#!/usr/bin/env bash
# Copyright 2026 The cupertino_ui_alt Authors
# Use of this source code is governed by a BSD-style license that can be
# found in the LICENSE file.
#
# Regenerates the typed platform channel from pigeons/cupertino_native.dart.
#
# Writes:
#   lib/src/native/generated/cupertino_native.g.dart
#   ios/Classes/Generated/CupertinoNative.g.swift
#   macos/Classes/Generated/CupertinoNative.g.swift   (a copy — Pigeon emits
#       the `#if os(iOS) import Flutter #elseif os(macOS) import FlutterMacOS`
#       guard itself, so one file serves both platforms)
#
# With --check it writes nothing and instead fails if the committed output is
# not what the schema produces, which is the guard against a generated file
# edited by hand or a schema change committed without regenerating.
#
# Pigeon is run from a throwaway package rather than from this one. Pigeon
# resolves its input with the analyzer, and resolving it inside this package
# pulls in the whole fork of cupertino_ui — about 7800 public declarations and
# the 1969-test suite beside them. That took over four minutes and 100% of a
# core; from an empty package the same schema takes four seconds. Nothing about
# the schema needs this package's own sources, so it does not get them.

set -euo pipefail

CHECK=0
case "${1-}" in
  --check) CHECK=1 ;;
  "") ;;
  *) echo "usage: $0 [--check]" >&2; exit 2 ;;
esac

cd "$(dirname "$0")/.."
ROOT="$PWD"
DART="$ROOT/.fvm/flutter_sdk/bin/dart"
[ -x "$DART" ] || { echo "no Dart at $DART; is fvm set up?" >&2; exit 1; }

PIGEON_VERSION=$(
  "$DART" pub deps --style=compact 2>/dev/null |
    sed -n 's/^- pigeon \([0-9][0-9.]*\).*/\1/p' | head -1
)
[ -n "$PIGEON_VERSION" ] || { echo "pigeon is not a dependency of this package" >&2; exit 1; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/pigeons"
cat > "$WORK/pubspec.yaml" <<EOF
name: cupertino_ui_alt_pigeon_host
publish_to: none
environment:
  sdk: ^3.8.0
dev_dependencies:
  pigeon: $PIGEON_VERSION
EOF
cp "$ROOT"/pigeons/*.dart "$WORK/pigeons/"

echo "pigeon $PIGEON_VERSION"
( cd "$WORK" && "$DART" pub get >/dev/null )

DART_OUT="lib/src/native/generated/cupertino_native.g.dart"
IOS_OUT="ios/Classes/Generated/CupertinoNative.g.swift"
MACOS_OUT="macos/Classes/Generated/CupertinoNative.g.swift"

mkdir -p "$ROOT/$(dirname "$DART_OUT")" "$ROOT/$(dirname "$IOS_OUT")" \
  "$ROOT/$(dirname "$MACOS_OUT")"

# The output paths come from the schema's own @ConfigurePigeon, which takes
# precedence over --dart_out/--swift_out, so they land under the throwaway
# package at the same relative paths they have here and are moved into place
# afterwards.
( cd "$WORK" && "$DART" run pigeon --input pigeons/cupertino_native.dart )

STAGE="$WORK/stage"
mkdir -p "$STAGE"
mv "$WORK/$DART_OUT" "$STAGE/dart"
mv "$WORK/$IOS_OUT" "$STAGE/swift"

# Pigeon 26.3.2 crashes casting PigeonOptions.copyrightHeader for Swift, so
# the licence header is prepended here rather than configured in the schema.
prepend_header() {
  local file="$1"
  local tmp
  tmp=$(mktemp)
  cat > "$tmp" <<'HDR'
// Copyright 2026 The cupertino_ui_alt Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
//
// Generated from pigeons/cupertino_native.dart by tool/pigeon.sh. Do not edit.

HDR
  cat "$file" >> "$tmp"
  mv "$tmp" "$file"
}

prepend_header "$STAGE/dart"
prepend_header "$STAGE/swift"
# The staged file sits outside this package, so `dart format` would not find
# analysis_options.yaml and would fall back to 80 columns, leaving the
# committed file permanently "out of date" under --check. Take the width from
# the one place that declares it.
PAGE_WIDTH=$(sed -n 's/^  page_width: \([0-9]*\)$/\1/p' "$ROOT/analysis_options.yaml" | head -1)
[ -n "$PAGE_WIDTH" ] || { echo "no page_width in analysis_options.yaml" >&2; exit 1; }
"$DART" format --line-length "$PAGE_WIDTH" "$STAGE/dart" >/dev/null

if [ "$CHECK" = 1 ]; then
  status=0
  check_one() {
    local generated="$1" committed="$2"
    if ! diff -q "$generated" "$ROOT/$committed" >/dev/null 2>&1; then
      echo "out of date: $committed" >&2
      diff -u "$ROOT/$committed" "$generated" | head -40 >&2
      status=1
    fi
  }
  check_one "$STAGE/dart" "$DART_OUT"
  check_one "$STAGE/swift" "$IOS_OUT"
  check_one "$STAGE/swift" "$MACOS_OUT"
  if [ "$status" != 0 ]; then
    echo >&2
    echo "Run tool/pigeon.sh and commit the result." >&2
    exit 1
  fi
  echo "generated output matches pigeons/cupertino_native.dart"
  exit 0
fi

cp "$STAGE/dart" "$ROOT/$DART_OUT"
cp "$STAGE/swift" "$ROOT/$IOS_OUT"
# One file serves both platforms: Pigeon emits the
# `#if os(iOS) import Flutter #elseif os(macOS) import FlutterMacOS` guard.
cp "$STAGE/swift" "$ROOT/$MACOS_OUT"

echo "wrote:"
echo "  $DART_OUT"
echo "  $IOS_OUT"
echo "  $MACOS_OUT"
