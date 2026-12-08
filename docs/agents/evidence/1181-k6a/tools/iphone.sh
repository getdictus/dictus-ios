#!/bin/zsh
# iphone.sh: one iPhone 17 Pro for this thread. develop's build, then this branch's, each with the
# « Clavier iPad » switch off and on, upright and turned, idle and "bonj" typed. Deleted after.
S=/private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-feature-1181-ipad-k6a-t-25a07f9ff14bcd06/44647589-f098-473e-b378-435cb1abbeec/scratchpad
U=$(xcrun simctl create dictus-k6a-iphone17pro com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-2); echo "created $U"
simslim on $U --keep com.apple.remindd >/dev/null 2>&1
xcrun simctl bootstatus $U -b >/dev/null 2>&1
xcrun simctl install $U $S/bin/KbProbe.app
for build in develop k6a2; do
  xcrun simctl bootstatus $U -b >/dev/null 2>&1 || { xcrun simctl boot $U; xcrun simctl bootstatus $U -b >/dev/null 2>&1; }
  xcrun simctl install $U $S/apps/$build/DictusApp.app && echo "installed $build"
  export GROUP=$(xcrun simctl get_app_container $U com.pivi.dictus group.solutions.pivi.dictus)
  source $S/k6a/lib.sh; fullaccess
  SCALE=3 SCANOFF=56 zsh $S/k6a/run.sh $U iphone-$build 402 874 "dictus-off dictus-on"
done
xcrun simctl shutdown $U; xcrun simctl delete $U && echo "deleted iphone"
