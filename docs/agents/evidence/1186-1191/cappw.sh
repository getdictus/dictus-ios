#!/bin/zsh
# cappw.sh <app-dir> <out-prefix> <appearance> [palette=… pro=… adjusted=…]
# Like cap.sh, but captures the Pro hub and the paywall (Home › Dictus Pro › Continuer avec Dictus Pro).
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
w() { if [ -n "$3" ]; then xcrun simctl spawn $UDID defaults write "$P" $1 $2 $3; else xcrun simctl spawn $UDID defaults delete "$P" $1 >/dev/null 2>&1; fi; }
w dictus.accent.palette -string "$palette"
w dictus.accent.proPaletteEnabled -bool "$pro"
w dictus.accent.adjustedBlueEnabled -bool "$adjusted"
xcrun simctl ui $UDID appearance $LOOK
xcrun simctl launch $UDID com.pivi.dictus >/dev/null || exit 1
sleep 6
$AXE tap --label "Dictus Pro, 4 fonctionnalités actives" --tap-style physical --udid $UDID >/dev/null 2>&1
sleep 4
xcrun simctl io $UDID screenshot $OUT-hub.png >/dev/null 2>&1
$AXE tap --id proHub.continueToOffers --tap-style physical --udid $UDID >/dev/null 2>&1
sleep 6
xcrun simctl io $UDID screenshot $OUT-paywall.png >/dev/null 2>&1
echo "captured $OUT ($LOOK; palette=$palette pro=$pro adjusted=$adjusted) $(plutil -extract GitCommitSHA raw -o - $APP/DictusApp.app/DictusBuildInfo.plist)"
