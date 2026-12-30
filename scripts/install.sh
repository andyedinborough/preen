#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
dest_dir=${1:-"${HOME}/Applications"}
app="$root/dist/Preen.app"
dest="$dest_dir/Preen.app"

if [ ! -d "$app" ]; then
  sh "$root/scripts/package.sh"
fi

if [ ! -x "$app/Contents/MacOS/Preen" ]; then
  echo "missing packaged app: $app" >&2
  exit 1
fi

mkdir -p "$dest_dir"

if pgrep -x Preen >/dev/null 2>&1; then
  osascript -e 'tell application "Preen" to quit' >/dev/null 2>&1 || true
  i=0
  while pgrep -x Preen >/dev/null 2>&1 && [ "$i" -lt 20 ]; do
    sleep 0.1
    i=$((i + 1))
  done
  if pgrep -x Preen >/dev/null 2>&1; then
    killall Preen >/dev/null 2>&1 || true
  fi
fi

rm -rf "$dest"
ditto "$app" "$dest"
xattr -dr com.apple.quarantine "$dest" >/dev/null 2>&1 || true

echo "$dest"
