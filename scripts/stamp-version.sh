#!/bin/sh
set -eu

ver=${1:-}
case "$ver" in
  ""|*[!0-9.]*)
    echo "usage: stamp-version.sh 1.2.3" >&2
    exit 1
    ;;
esac

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)

python3 - "$root" "$ver" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
ver = sys.argv[2]
package = root / "package.blood"
text = package.read_text()
updated, n = re.subn(r'version: "[^"]*"', f'version: "{ver}"', text, count=1)
if n != 1:
    raise SystemExit("package.blood version was not updated")
package.write_text(updated)
version = root / "src/app/version.blood"
body = version.read_text()
updated, n = re.subn(r'"[0-9][^"]*"', f'"{ver}"', body, count=1)
if n != 1:
    raise SystemExit("version.blood was not updated")
version.write_text(updated)
PY
