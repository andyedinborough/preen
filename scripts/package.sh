#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$root"

if ! command -v blood >/dev/null 2>&1; then
  if [ -x "${HOME:-}/.blood/bin/blood" ]; then
    PATH="${HOME}/.blood/bin:$PATH"
    export PATH
  else
    echo "blood is not on PATH" >&2
    exit 1
  fi
fi

blood build --release -o preen
sh "$root/scripts/package-macos.sh" "$root/preen" "$root/dist" >/dev/null
ditto -c -k --keepParent "$root/dist/Preen.app" "$root/dist/preen-macos-arm64.zip"

echo "$root/dist/Preen.app"
echo "$root/dist/preen-macos-arm64.zip"
