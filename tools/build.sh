#!/usr/bin/env bash
# bash tools/build.sh 1.9.0  ->  ClassMarks-1.9.0.zip and notes.md (that version's changelog)
set -euo pipefail
cd "$(dirname "$0")/.."
v="$1"
grep -q "^## Version: $v\r\?$" ClassMarks/ClassMarks.toc || { echo "ClassMarks.toc isn't at version $v"; exit 1; }
awk -v h="## $v" '$0 == h { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md > notes.md
[ -s notes.md ] || { echo "CHANGELOG.md has nothing for $v"; exit 1; }
rm -f "ClassMarks-$v.zip"
zip -qr "ClassMarks-$v.zip" ClassMarks
echo "ClassMarks-$v.zip"
