S=<scratch>; U=<udid>; G=~/Library/Developer/CoreSimulator/Devices/<udid>/data/Containers/Shared/AppGroup/<app group>; D=~/Library/Developer/CoreSimulator/Devices/<udid>/data/Containers/Data/Application/79362989-B4E9-4258-BF3D-81515EEB08AF
P=~/Library/Developer/CoreSimulator/Devices/<udid>/data/Containers/Shared/AppGroup/<app group>/Library/Preferences/group.solutions.pivi.dictus.plist
LOG=~/Library/Developer/CoreSimulator/Devices/<udid>/data/Containers/Shared/AppGroup/<app group>/dictus_debug.log
A=~/.t3/userdata/device/targets/t3-d6925b8034e8d94ced3f2b24/agent-device
pref(){ xcrun simctl spawn $U defaults write $P "$@"; }
apppid(){ for p in $(pgrep -x DictusApp); do case "$(ps -o comm= -p $p)" in *$U*) echo $p;; esac; done; }
