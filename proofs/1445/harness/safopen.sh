#!/bin/bash
# safopen.sh <udid> <x> <y>: opens the invented address in Safari and taps the address field, caret at its start.
export PATH=$HOME/.local/bin:$PATH; S=$(cd "$(dirname "$0")"; pwd)
xcrun simctl terminate $1 com.apple.mobilesafari 2>/dev/null; xcrun simctl openurl $1 "$(cat $S/url.txt)"; sleep 5
axe tap -x $2 -y $3 --udid $1 >/dev/null; sleep 2; axe key 80 --udid $1 >/dev/null
