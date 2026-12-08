#!/bin/bash
set -e
cd /tmp/iris-design783/app
rm -rf Design.app && mkdir -p Design.app
cp Info.plist Design.app/Info.plist
xcrun -sdk iphonesimulator swiftc -parse-as-library -swift-version 5 -target arm64-apple-ios18.0-simulator -Onone src/*.swift -o Design.app/Design 2>&1 | grep -E "error|warning: unre" | head -30
codesign -s - --force Design.app >/dev/null 2>&1
echo built
