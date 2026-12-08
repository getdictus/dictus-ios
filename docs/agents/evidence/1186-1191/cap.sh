#!/bin/zsh
# cap.sh <app-dir> <out-prefix> <appearance light|dark> [key=value ...]
# Reinstalls the build (which ends the app and the keyboard processes, nothing killed by
# hand), writes the App Group keys, then captures Home and the keyboard in Reminders.
# key=value: palette=<raw>, pro=YES|NO, adjusted=YES|NO. Omitted keys are deleted.
set -u
S=<scratch>
AXE=$S/axe-dl/x/axe
UDID=C3E38298-327E-4555-8C4E-9E348AE6E317
APP=$1; OUT=$2; LOOK=$3; shift 3
palette=""; pro=""; adjusted=""
for kv in "$@"; do
  case $kv in
    palette=*) palette=${kv#palette=} ;;
    pro=*) pro=${kv#pro=} ;;
    adjusted=*) adjusted=${kv#adjusted=} ;;
  esac
done
xcrun simctl install $UDID $APP/DictusApp.app || exit 1
G=$(xcrun simctl get_app_container $UDID com.pivi.dictus groups | awk '/group.solutions.pivi.dictus/{print $2}')
P="$G/Library/Preferences/group.solutions.pivi.dictus.plist"
w() { # key type value
  if [ -n "$3" ]; then xcrun simctl spawn $UDID defaults write "$P" $1 $2 $3
  else xcrun simctl spawn $UDID defaults delete "$P" $1 >/dev/null 2>&1; fi
}
w dictus.accent.palette -string "$palette"
w dictus.accent.proPaletteEnabled -bool "$pro"
w dictus.accent.adjustedBlueEnabled -bool "$adjusted"
xcrun simctl ui $UDID appearance $LOOK
xcrun simctl launch $UDID com.pivi.dictus >/dev/null || exit 1
sleep 6
xcrun simctl io $UDID screenshot $OUT-home.png >/dev/null 2>&1
xcrun simctl launch $UDID com.apple.reminders >/dev/null || exit 1
sleep 3
# The "Nouveau rappel" sheet stays open across runs; open it if it is not.
if ! $AXE describe-ui --udid $UDID 2>/dev/null | grep -q '"Titre"'; then
  $AXE tap --label Rappel --tap-style physical --udid $UDID >/dev/null 2>&1
  sleep 2
fi
# Focus the title field so the keyboard shows.
$AXE tap -x 200 -y 178 --tap-style physical --udid $UDID >/dev/null 2>&1
sleep 5
xcrun simctl io $UDID screenshot $OUT-keyboard.png >/dev/null 2>&1
echo "captured $OUT ($LOOK; palette=$palette pro=$pro adjusted=$adjusted) $(plutil -extract GitCommitSHA raw -o - $APP/DictusApp.app/DictusBuildInfo.plist)"
