"""summarise.py <run folder>: one line per attempt, read from the logs. `in the release`
means the keyboard logged the cross before DictusApp logged the end of the release."""
import glob, os, re, sys
for path in sorted(glob.glob(sys.argv[1] + '/*.release.log'), key=os.path.getmtime):
    name = os.path.basename(path)[:-len('.release.log')]
    added = re.search(r'addedMs=(\d+)', open(path).read().split('tap sent')[-1]).group(1)
    crossed = 'cross sent' in open(path).read()
    lines = open(path.replace('.release.log', '.log')).read().split('\n')
    taps = [i for i, l in enumerate(lines) if '<KBD> keyboardMicTapped' in l]
    if len(taps) < 2: print(name, 'VOID: no second mic tap'); continue
    lines = lines[taps[1]:]
    at = lambda s: next((i for i, l in enumerate(lines) if s in l), None)
    released, cross = at('<APP> warmStateReleased'), at('action=requestCancel')
    if released is None: print(name, 'VOID: the second tap came after the release'); continue
    rec = at('<APP> statusChanged from=idle to=recording') is not None
    out = f'{name}: added={added}ms '
    if not crossed: print(out + f'mic only, recorded={"yes" if rec else "NO"}'); continue
    if cross is None: print(out + 'VOID: the simulated cross did not reach the keyboard'); continue
    if 'reason=immediately-handoff' not in lines[released]: print(out + 'VOID: the first dictation had failed, no hand-off'); continue
    where = 'in the release' if cross < released else 'just after the release'
    whole = '\n'.join(lines); after = '\n'.join(lines[cross:]); yn = lambda b: 'YES' if b else 'no'
    last = [l for l in lines if '<KBD> statusChanged' in l][-1].split(' to=')[1].split()[0]
    print(out + f'cross {where}, keptByApp={yn("newerRequestKept" in whole)} '
        f'keyboardBackToStarting={yn("<KBD> statusChanged from=idle to=requested" in after)} '
        f'openedDictus={yn("coldStartURLReceived" in after)} recorded={yn(rec)} keyboardEndsOn={last}')
