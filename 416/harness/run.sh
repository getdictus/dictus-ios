#!/bin/zsh
# usage: run.sh <path to KeyboardWaveformView.swift> <label> <udid>
set -e
H=${0:a:h}; SRC=$1; LABEL=$2; UDID=$3
B=$H/build-$LABEL; rm -rf $B; mkdir -p $B/Harness416.app
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path); T=arm64-apple-ios17.0-simulator
xcrun swiftc -sdk $SDK -target $T -parse-as-library -emit-library -static -emit-module \
  -module-name DictusCore -emit-module-path $B/DictusCore.swiftmodule $H/core/*.swift -o $B/libDictusCore.a
cp $SRC $B/KeyboardWaveformView.swift
xcrun swiftc -sdk $SDK -target $T -I $B -L $B -lDictusCore $H/main.swift $B/KeyboardWaveformView.swift -o $B/Harness416.app/Harness416
cat > $B/Harness416.app/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.harness416</string>
<key>CFBundleExecutable</key><string>Harness416</string>
<key>CFBundleName</key><string>Harness416</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>MinimumOSVersion</key><string>17.0</string>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>UILaunchScreen</key><dict/>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
</dict></plist>
P
codesign -s - --force $B/Harness416.app >/dev/null 2>&1
xcrun simctl install $UDID $B/Harness416.app
OUT=$(xcrun simctl get_app_container $UDID local.harness416 data)/Documents/h416.txt
xcrun simctl terminate $UDID local.harness416 2>/dev/null || true
rm -f $OUT
xcrun simctl launch $UDID local.harness416 >/dev/null
for i in {1..40}; do grep -q "H416 done" $OUT 2>/dev/null && break; sleep 0.5; done
cat $OUT | tee $B/out.txt