#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Version"])' "$ROOT/metadata.json")"
OUTDIR="$ROOT/dist"
mkdir -p "$OUTDIR"
OUT="$OUTDIR/Simple-Plasma-Agenda-${VERSION}-source.zip"
rm -f "$OUT"
cd "$ROOT"
# A source package is portable; the executable is built locally by install.sh.
zip -qr "$OUT" metadata.json contents native scripts translate LICENSE NOTICE.md README.md CHANGELOG.md TESTING.md CONTRIBUTING.md AI_ASSISTED_DEVELOPMENT.md -x 'contents/bin/*' '*/__pycache__/*'
printf 'Created: %s\n' "$OUT"
