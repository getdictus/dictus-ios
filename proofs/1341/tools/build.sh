#!/bin/zsh
# build.sh: keyscan (Mac) and KbProbe.app (simulator, iOS 26.0+, iPad native). No Xcode project.
set -e
T=${0:A:h}; B=${T:h}/bin; mkdir -p $B/KbProbe.app
xcrun swiftc -O $T/keyscan.swift -o $B/keyscan
xcrun swiftc -sdk $(xcrun --sdk iphonesimulator --show-sdk-path) -target arm64-apple-ios26.0-simulator $T/kbprobe.swift -o $B/KbProbe.app/KbProbe
cat > $B/KbProbe.app/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>study.kbprobe</string><key>CFBundleExecutable</key><string>KbProbe</string>
<key>CFBundleName</key><string>KbProbe</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1.0</string>
<key>MinimumOSVersion</key><string>26.0</string><key>UIDeviceFamily</key><array><integer>1</integer><integer>2</integer></array>
<key>UILaunchScreen</key><dict/><key>LSRequiresIPhoneOS</key><true/>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
<key>UISupportedInterfaceOrientations~ipad</key><array><string>UIInterfaceOrientationPortrait</string><string>UIInterfaceOrientationPortraitUpsideDown</string><string>UIInterfaceOrientationLandscapeLeft</string><string>UIInterfaceOrientationLandscapeRight</string></array>
</dict></plist>
P
codesign -s - -f $B/KbProbe.app
