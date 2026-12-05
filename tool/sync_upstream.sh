#!/usr/bin/env bash
# Fetches an upstream cupertino_ui release into .upstream/<version>/ so the
# fork can be diffed against it.
#
#   tool/sync_upstream.sh 1.1.8
#   diff -ru .upstream/1.1.8/lib/src lib/src | less
#
# Paths under lib/src/ are kept identical to upstream precisely so that this
# diff stays readable. Our own code lives in lib/src/native/, which upstream
# does not have, so it shows up as "Only in lib/src" and nothing else.
set -euo pipefail

version="${1:-}"
if [[ -z "$version" ]]; then
  echo "usage: $0 <version>   (e.g. $0 1.1.8)" >&2
  exit 2
fi

dest=".upstream/$version"
if [[ -d "$dest" ]]; then
  echo "$dest already exists" >&2
  exit 0
fi

mkdir -p "$dest"
url="https://pub.dev/api/archives/cupertino_ui-$version.tar.gz"
echo "fetching $url"
curl -fsSL "$url" | tar xz -C "$dest"
echo "extracted to $dest"
echo
echo "compare with:"
echo "  diff -ru $dest/lib/src lib/src"
echo "  diff -ru $dest/test test"
echo
echo "our divergences inside forked files are all marked; list them with:"
echo "  grep -rn 'cupertino_ui_alt:' lib/src --include='*.dart' | grep -v '^lib/src/native/'"
