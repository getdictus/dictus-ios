import os,plistlib,sys
p=os.path.expanduser("~/Library/Developer/CoreSimulator/Devices/%s/data/Library/Preferences/.GlobalPreferences.plist"%sys.argv[1]); d=plistlib.load(open(p,'rb')) if os.path.exists(p) else {}
d.update(AppleLanguages=['fr-FR','en-GB'],AppleLocale='fr_FR',AppleKeyboards=['fr_FR@sw=AZERTY-French;hw=Automatic','en_US@sw=QWERTY;hw=Automatic','emoji@sw=Emoji','com.pivi.dictus.keyboard'],AppleKeyboardsExpanded=1)
os.makedirs(os.path.dirname(p),exist_ok=True); plistlib.dump(d,open(p,'wb'))
