"""tap-in-release.py <release.log> <udid> <x> <y> <delay s>

Taps when the release begins. axe takes too long to start, so it is started beforehand, held in
its first step with SIGSTOP, and let go when the library logs `release begins`."""
import datetime, os, signal, subprocess, sys, time
log, udid, x, y, delay = sys.argv[1:]
count = lambda: open(log).read().count('release begins')
before = count()
p = subprocess.Popen(['axe', 'batch', '--udid', udid, '--step', 'sleep 1.2', '--step',
    f'touch -x {x} -y {y} --down', '--step', 'sleep 0.03', '--step', f'touch -x {x} -y {y} --up'],
    stdout=subprocess.DEVNULL)
time.sleep(0.9); os.kill(p.pid, signal.SIGSTOP)
end = time.time() + 40; ok = False
while time.time() < end:
    if count() > before: ok = True; break
    time.sleep(0.002)
if not ok: p.kill(); sys.exit(1)
time.sleep(float(delay)); os.kill(p.pid, signal.SIGCONT)
now = datetime.datetime.now().strftime('%H:%M:%S.%f')[:-3]
open(log, 'a').write(f'{now} tap sent\n'); sys.exit(p.wait())
