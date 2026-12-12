#!/bin/zsh
# build.sh: builds the #1181 study tools into ../bin. Mac tools (keyscan, barscan, rotate, hosttap,
# hostdrag), the simulator helper hinge, and KbProbe.app (iPhone + iPad) with the hingekbd keyboard.
set -e
T=${0:A:h}; B=${T:h}/bin; mkdir -p $B
SIM=$(xcrun --sdk iphonesimulator --show-sdk-path)
for t in keyscan barscan; do xcrun swiftc -O $T/$t.swift -o $B/$t; done
for t in rotate hosttap hostdrag; do clang -fobjc-arc -framework Foundation -framework AppKit $T/$t.m -o $B/$t; done
xcrun --sdk iphonesimulator clang -target arm64-apple-ios26.0-simulator -fobjc-arc -framework Foundation -framework IOKit $T/hinge.m -o $B/hinge
codesign -s - -f $B/hinge >/dev/null 2>&1
mkapp() { # bundle-id dir families
  local A=$B/$2; rm -rf $A; mkdir -p $A/PlugIns/HingeKbd.appex
  xcrun swiftc -sdk $SIM -target arm64-apple-ios27.0-simulator $T/kbprobe.swift -o $A/KbProbe
  cat > $A/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$1</string><key>CFBundleExecutable</key><string>KbProbe</string>
<key>CFBundleName</key><string>KbProbe</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1.0</string>
<key>MinimumOSVersion</key><string>27.0</string><key>UIDeviceFamily</key><array>$3</array>
<key>UILaunchScreen</key><dict/><key>LSRequiresIPhoneOS</key><true/>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string><string>UIInterfaceOrientationLandscapeLeft</string><string>UIInterfaceOrientationLandscapeRight</string></array>
<key>UISupportedInterfaceOrientations~ipad</key><array><string>UIInterfaceOrientationPortrait</string><string>UIInterfaceOrientationPortraitUpsideDown</string><string>UIInterfaceOrientationLandscapeLeft</string><string>UIInterfaceOrientationLandscapeRight</string></array>
</dict></plist>
P
  local E=$A/PlugIns/HingeKbd.appex
  xcrun swiftc -sdk $SIM -target arm64-apple-ios27.0-simulator -application-extension -parse-as-library -module-name HingeKbd \
    $T/hingekbd.swift -Xlinker -e -Xlinker _NSExtensionMain -o $E/HingeKbd
  cat > $E/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$1.hingekbd</string><key>CFBundleExecutable</key><string>HingeKbd</string>
<key>CFBundleName</key><string>HingeKbd</string><key>CFBundleDisplayName</key><string>HingeKbd</string><key>CFBundlePackageType</key><string>XPC!</string>
<key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1.0</string><key>MinimumOSVersion</key><string>27.0</string>
<key>UIDeviceFamily</key><array>$3</array>
<key>NSExtension</key><dict><key>NSExtensionPointIdentifier</key><string>com.apple.keyboard-service</string>
<key>NSExtensionPrincipalClass</key><string>HingeKbd.KeyboardViewController</string>
<key>NSExtensionAttributes</key><dict><key>IsASCIICapable</key><false/><key>PrefersRightToLeft</key><false/>
<key>PrimaryLanguage</key><string>fr-FR</string><key>RequestsOpenAccess</key><false/></dict></dict>
</dict></plist>
P
  codesign -s - -f $E >/dev/null 2>&1; codesign -s - -f $A >/dev/null 2>&1
}
mkapp study.kbprobe KbProbe.app "<integer>1</integer><integer>2</integer>"
mkapp study.kbprobe.phone KbProbePhone.app "<integer>1</integer>"
echo built: $(ls $B)
