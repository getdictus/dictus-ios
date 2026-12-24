"""Read-only: list the lock/pgrep waiting calls of the last 30 days in the session logs."""
import datetime, json, os, re, sys
from multiprocessing import Pool

ROOT = os.path.expanduser('~/.claude/projects')
NOW = datetime.datetime(2026, 12, 24, 22, 30, tzinfo=datetime.timezone.utc)
LO = NOW - datetime.timedelta(days=30)
WAIT = re.compile(r'swipe-xcode|pgrep[^\n]{0,40}xcodebuild')
LOOP = re.compile(r'sleep|until|while')


def when(s):
    return datetime.datetime.fromisoformat(s.replace('Z', '+00:00'))


def scan(path):
    calls, res, note = {}, {}, {}
    for line in open(path, errors='replace'):
        if not ('tool_use' in line or 'tool_result' in line or 'task-notification' in line):
            continue
        maybe_call = 'swipe-xcode' in line or 'xcodebuild' in line
        maybe_end = calls and any(i in line for i in calls)
        if not maybe_call and not maybe_end:
            continue
        try:
            d = json.loads(line)
        except ValueError:
            continue
        ts = d.get('timestamp')
        if not ts:
            continue
        m = d.get('message')
        c = m.get('content') if isinstance(m, dict) else None
        for b in c if isinstance(c, list) else []:
            if not isinstance(b, dict):
                continue
            if b.get('type') == 'tool_use':
                inp = b.get('input') or {}
                cmd = str(inp.get('command', ''))
                if WAIT.search(cmd) and LOOP.search(cmd):
                    bg = bool(inp.get('run_in_background')) or b['name'] == 'Monitor'
                    calls[b['id']] = (ts, b['name'], bg, cmd)
            elif b.get('type') == 'tool_result' and b.get('tool_use_id') in calls:
                x = b.get('content')
                res[b['tool_use_id']] = (ts, x if isinstance(x, str) else json.dumps(x))
        if 'task-notification' in line:
            for i in re.findall(r'<tool-use-id>([^<]+)', line):
                note.setdefault(i, ts)
    out = []
    for i, (ts, tool, bg, cmd) in calls.items():
        if not LO <= when(ts) <= NOW:
            continue
        first = res.get(i, (None, ''))
        moved = 'moved to the background' in first[1]
        end = note.get(i) if bg or moved else first[0]
        out.append(dict(id=i, session=os.path.basename(path), start=ts, end=end, bg=bg, moved=moved,
                        dur=(when(end) - when(ts)).total_seconds() if end else None,
                        tool=tool, cmd=cmd, out=first[1][:3000]))
    return out


if __name__ == '__main__':
    files = [os.path.join(d, f) for d, _, fs in os.walk(ROOT) for f in fs if f.endswith('.jsonl')]
    files = [f for f in files if os.path.getmtime(f) > LO.timestamp()]
    files.sort(key=os.path.getsize, reverse=True)
    rows = {}
    with Pool(3) as pool:
        for part in pool.imap_unordered(scan, files):
            for r in part:
                rows.setdefault(r['id'], r)
    rows = sorted(rows.values(), key=lambda r: r['start'])
    json.dump(rows, open(sys.argv[1], 'w'))
    for bg in (False, True):
        sel = [r for r in rows if r['bg'] is bg]
        d = sorted(r['dur'] for r in sel if r['dur'] is not None)
        print('background' if bg else 'foreground', len(sel), 'ended', len(d), 'hours',
              round(sum(d) / 3600, 2), 'p90', d[int(.9 * len(d))] if d else None)
