#!/usr/bin/env python3
"""ctl.py switch <row label> | pref <key> <0|1> | reopen | current"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kb  # noqa: E402

cmd = sys.argv[1]
if cmd == "switch":
    if kb.current_keyboard() != ("apple" if "English" in sys.argv[2] else "dictus"):
        kb.switch_keyboard(sys.argv[2])
    print(kb.current_keyboard())
elif cmd == "pref":
    kb.set_pref(sys.argv[2], sys.argv[3] == "1")
elif cmd == "reopen":
    kb.reopen()
    print(kb.current_keyboard())
elif cmd == "current":
    print(kb.current_keyboard())
