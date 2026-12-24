import sys; from sess import *
s = attach(sys.argv[1]); C = f"{S}/caps/{s.name}"
exec(open("more.py").read().split("C = f")[0].split("PL =")[1].join(["PL =", ""])) if 0 else None
PL = f"{s.group}/Library/Preferences/group.solutions.pivi.dictus.plist"
def lang(l, k):
    sim("terminate", s.u, "study.kbprobe"); d = lambda *a: sim("spawn", s.u, "defaults", "write", PL, *a)
    d("dictus.language", l); d("dictus.keyboardLayout", k); print(d("dictus.keyboardLayoutsByLanguage", "-dict", l, k).stderr)
    sim("spawn", s.u, "pkill", "-f", "DictusKeyboard"); time.sleep(1)
sim("terminate", s.u, "study.kbcompat")
for l, k in (("en", "qwerty"), ("es", "qwerty"), ("de", "qwertz")):
    lang(l, k); print(l, s.host()); s.shot(f"{C}/after-{l}-letters.png")
    s.tap(105, 1100); time.sleep(1); s.shot(f"{C}/after-{l}-123.png"); s.tap(35, 1037); time.sleep(1); s.shot(f"{C}/after-{l}-symbols.png")
    if l == "de":
        s.tap(105, 1100); time.sleep(.6); s.tap(634, 1037); time.sleep(.3); s.tap(35, 1037); time.sleep(.3); s.tap(634, 1037); time.sleep(.6); print(repr(s.text()))
lang("fr", "azerty"); print(s.host())
# floating, from Apple's keyboard: pinch, then Dictus
s.tap(35, 1100); time.sleep(2); print("apple", s.isapple())
if s.isapple():
    print(s.axe("gesture", "pinch", "--scale", "0.3", "-x", "378", "-y", "960", "--radius", "200").stderr[-200:]); time.sleep(3); s.shot(f"{C}/float-apple.png"); print(s.find("inputView", 2))
