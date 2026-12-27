#!/bin/bash
# Stage a local release from the same archive that a user installs.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
skill=codex-pet-2-cursor
work=$(mktemp -d "$root/dist/.release.XXXXXX")
trap 'rm -rf "$work"' EXIT
ditto -x -k "dist/$skill.zip" "$work"
template="$work/$skill/assets/template"
version=$(plutil -extract CFBundleShortVersionString raw "$template/Info.plist")
out="$root/dist/v$version"
if [[ -e "$out" || -L "$out" ]]; then
    echo "Release directory already exists: $out" >&2
    exit 1
fi
test -s "releases/v$version.md"
cmp LICENSE "$template/LICENSE"
grep -Fq "version=\"$version.0\"" "$template/Windows/Elsa.manifest"
grep -Fq "VALUE \"ProductVersion\", \"$version\"" "$template/Windows/Resources.rc"
python3 -B "$work/$skill/scripts/cursor.py" create --elsa --out "$work/Elsa"
(
    cd "$work/Elsa"
    make -s -j4 test smoke windows-check zip preview
    bash "$root/Tools/Demo.sh"
)
mkdir "$work/upload"
cp "dist/$skill.zip" "$work/upload/"
cd "$work/Elsa/dist"
cp ElsaCursor-{macOS-universal.zip,Windows-x64.exe,Windows-arm64.exe,demo.mp4,actions.mp4} "$work/upload/"
cd "$work/upload"
LC_ALL=C shasum -a 256 *.exe *.mp4 *.zip > SHA256SUMS
shasum -a 256 -c SHA256SUMS
mv "$work/upload" "$out"
echo "Ready for local review in $out"
