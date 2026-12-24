"""tap-in-release.py <release.log> <udid> <x> <y> <delay s> [<cross x> <cross delay s>]

Taps when the release begins, and with the two last arguments taps the cross that many seconds
after the mic. axe takes too long to start, so each tap is started beforehand, held in its first
step with SIGSTOP, and let go when the library logs `release begins`. One axe process per tap:
the second touch of a single `axe batch` never reached the keyboard."""
import datetime, os, signal, subprocess, sys, time
log, udid, x, y, delay = sys.argv[1:6]; cross = sys.argv[6:]
count = lambda: open(log).read().count('release begins')
before = count()
def held(x, press):
    return subprocess.Popen(['axe', 'batch', '--udid', udid, '--step', 'sleep 1.2', '--step',
        f'touch -x {x} -y {y} --down', '--step', f'sleep {press}', '--step', f'touch -x {x} -y {y} --up'],
        stdout=subprocess.DEVNULL)
def let_go(p, name):
    os.kill(p.pid, signal.SIGCONT)
    now = datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3]
    open(log, 'a').write(f'{now} {name} sent\n')
taps = [held(x, 0.03)] + ([held(cross[0], 0.08)] if cross else [])
time.sleep(0.9)
for p in taps: os.kill(p.pid, signal.SIGSTOP)
end = time.time() + 40; ok = False
while time.time() < end:
    if count() > before: ok = True; break
    time.sleep(0.002)
if not ok:
    for p in taps: p.kill()
    sys.exit(1)
time.sleep(float(delay)); let_go(taps[0], 'tap')
if cross: time.sleep(float(cross[1])); let_go(taps[1], 'cross')
sys.exit(max(p.wait() for p in taps))
