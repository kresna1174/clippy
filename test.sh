#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

developer_dir="$(xcode-select -p)"
if [[ "$developer_dir" == */CommandLineTools ]]; then
    swift test --disable-xctest \
        -Xswiftc -F -Xswiftc "$developer_dir/Library/Developer/Frameworks" \
        -Xlinker -rpath -Xlinker "$developer_dir/Library/Developer/Frameworks" \
        -Xlinker -rpath -Xlinker "$developer_dir/Library/Developer/usr/lib" "$@"
else
    swift test --disable-xctest "$@"
fi
