"""An iPad Pro 13" on iOS 26.5, stock (Apple's French model needs it), French keyboard only."""
import sys; from simlib import *
s = Sim("k4b-apple26", "iPad-Pro-13-inch-M5-12GB", runtime="iOS-26-5"); open(f"{S}/k4b-apple26.udid", "w").write(s.u)
g = f"{s.d}/Library/Preferences/.GlobalPreferences.plist"; os.makedirs(os.path.dirname(g), exist_ok=True)
d = plistlib.load(open(g, "rb")) if os.path.exists(g) else {}
d.update(AppleKeyboards=["fr_FR@sw=AZERTY-French;hw=Automatic", "emoji@sw=Emoji"], AppleKeyboardsExpanded=1, AppleLanguages=["fr"], AppleLocale="fr_FR")
plistlib.dump(d, open(g, "wb"), fmt=plistlib.FMT_BINARY); s.boot(); s.install(f"{S}/work/bin/new/KbProbe.app")
sim("status_bar", s.u, "override", "--time", "09:41", "--batteryLevel", "100", "--batteryState", "charged")
