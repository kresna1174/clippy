#!/bin/bash
set -euo pipefail

if [[ $# -ne 2 || ! "$1" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.-]+)?$ ]]; then
    echo "Usage: bash scripts/package-macos.sh v1.0.0-beta.1 output-directory" >&2
    exit 2
fi

version="$1"
mkdir -p "$2"
output_dir="$(cd "$2" && pwd)"
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_dir"

swift build -c release
build_dir="$(swift build -c release --show-bin-path)"
arch="$(uname -m)"
stage="$(mktemp -d "${TMPDIR:-/tmp}/clippy-package.XXXXXX")"
trap 'rm -R "$stage"' EXIT
app="$stage/Clippy.app"

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$build_dir/Clippy" "$app/Contents/MacOS/Clippy"
cp Sources/App/Info.plist "$app/Contents/Info.plist"
cp Sources/App/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
for bundle in "$build_dir"/*.bundle; do
    if [[ -d "$bundle" ]]; then
        ditto "$bundle" "$app/Contents/Resources/${bundle##*/}"
    fi
done

numeric_version="${version#v}"
numeric_version="${numeric_version%%-*}"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $numeric_version" "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"

archive="Clippy-${version}-macos-${arch}.app.zip"
ditto -c -k --keepParent "$app" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/verification"
codesign --verify --deep --strict "$stage/verification/Clippy.app"
cd "$stage"
shasum -a 256 "$archive" > SHA256SUMS.txt
cp "$archive" SHA256SUMS.txt "$output_dir/"
