#!/bin/bash
# install.sh <app>: fresh install, onboarded, Full Access, autocorrect and swipe typing off
S=<scratch>; U=$(cat $S/udid); B=com.pivi.dictus
xcrun simctl terminate $U $B 2>/dev/null; xcrun simctl terminate $U dev.s614.host 2>/dev/null
xcrun simctl uninstall $U $B; xcrun simctl install $U $S/apps/$1.app || exit 1; xcrun simctl install $U $S/host/Host.app || exit 1
G=$(xcrun simctl get_app_container $U $B groups | awk -F'\t' '/pivi.dictus/{print $2}'); echo "$G" > $S/group
P="$G/Library/Preferences/group.solutions.pivi.dictus.plist"
xcrun simctl spawn $U defaults write "$P" dictus.hasCompletedOnboarding -bool true
xcrun simctl spawn $U defaults write "$P" dictus.autocorrectEnabled -bool false
xcrun simctl spawn $U defaults write "$P" dictus.keyboard.swipeTyping -bool false
xcrun simctl spawn $U defaults write "$P" dictus.language fr
xcrun simctl spawn $U defaults write "$P" dictus.keyboardLayout azerty
T=$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/TCC/TCC.db
sqlite3 "$T" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,flags) VALUES ('kTCCServiceKeyboardNetwork','com.pivi.dictus',0,2,2,1,0);"
xcrun simctl spawn $U launchctl kill TERM user/foreground/com.apple.tccd
plutil -p $S/apps/$1.app/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist; echo "$G"
