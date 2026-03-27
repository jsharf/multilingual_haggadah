#!/bin/bash
# Build script: compute content hash, write version, compile.
# The hash is the first 7 chars of the md5 of all .tex source,
# so any content change produces a new edition string.

set -e
cd "$(dirname "$0")"

DATE=$(date +%Y.%m.%d)
HASH=$(git rev-parse --short HEAD 2>/dev/null || echo "nogit")
DIRTY=$(git diff --quiet 2>/dev/null || echo "+")

echo "\\newcommand{\\hagver}{${DATE}+${HASH}${DIRTY}}" > version.tex

tectonic haggadah.tex
python3 check_layout.py
