#!/bin/zsh
# switch.sh on|off: writes « Letters when switching fields » (#1222) into the simulator's App Group,
# as the Experiments switch does. The keyboard reads it at its next appearance.
S=${0:A:h}; U=$(cat $S/udid); GROUP=$(cat $S/group)
xcrun simctl spawn $U defaults write $GROUP/Library/Preferences/group.solutions.pivi.dictus \
  dictus.keyboard.lettersOnFieldSwitch -bool $([ "$1" = on ] && echo YES || echo NO)
xcrun simctl spawn $U defaults read $GROUP/Library/Preferences/group.solutions.pivi.dictus dictus.keyboard.lettersOnFieldSwitch
