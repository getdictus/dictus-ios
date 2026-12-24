"""link-library.py <app>: adds no-mic.dylib to a copy of DictusApp.app, so every launch loads it."""
import struct, subprocess, sys, shutil, os
app = sys.argv[1]; here = os.path.dirname(os.path.abspath(__file__))
exe = app + '/DictusApp.debug.dylib'; d = bytearray(open(exe, 'rb').read())
assert struct.unpack_from('<I', d)[0] == 0xfeedfacf, 'expected a thin 64-bit binary'
n, size = struct.unpack_from('<II', d, 16)
name = b'@executable_path/no-mic.dylib\0'; ln = (24 + len(name) + 7) // 8 * 8
cmd = struct.pack('<6I', 0xC, ln, 24, 0, 0x10000, 0x10000) + name
cmd += b'\0' * (ln - len(cmd)); end = 32 + size
assert not any(d[end:end + ln]), 'no room in the header'
d[end:end + ln] = cmd; struct.pack_into('<II', d, 16, n + 1, size + ln)
ent = subprocess.run(['codesign', '-d', '--entitlements', '-', '--xml', app], capture_output=True).stdout
open(app + '.ent', 'wb').write(ent)
open(exe, 'wb').write(d); shutil.copy(here + '/no-mic.dylib', app)
for f in (app + '/no-mic.dylib', exe): subprocess.check_call(['codesign', '-s', '-', '-f', f])
subprocess.check_call(['codesign', '-s', '-', '-f'] + (['--entitlements', app + '.ent'] if ent else []) + [app])
