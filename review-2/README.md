# Second review: points 1 to 4

M1 Pro, 16 GB, macOS 27.2. heavy.sh at 0aebb082 unless a file name says otherwise.

- `before-9e7ee597-points.txt`: the 14 new checks on the version before, 6 fail. `variant-without-last-reread.txt`: the new version minus one step (the last look at the record); its "reread" check fails as it should. In that file, and only there, the INT/TERM "before perl is ready" checks are invalid: that first test sent the signal to the wrong process. `points-test.sh` is the corrected one.
- `pass1-*` to `pass3-*`: the three ordered passes. `pass4-*` to `pass6-*`: three more, same checks and limits, with the measured values printed and a freeze probe that uses neither heavy.sh nor a lock.
- `survivor-*`: the surviving child, 3 x 40.
- One old check looked for text that is no longer shown (the content of the old folder). It now looks for the folder's path. No limit was changed.

## The four failures

Pass 1, three failures. The ten cases run side by side, each on its own lock. Files they created, in seconds from the start: no case wrote anything between 3.10 and 9.89.

```
-0.02 out-codes; -0.02 out-timeout; -0.01 out-queue; -0.01 out-nested; -0.01 out-kill; -0.00 out-waiter; 0.01 
out-signal; 0.02 codes.lock; 0.02 timeout.lock; 0.03 queue.lock; 0.03 out-child; 0.04 kill.lock; 0.04 
out-legacy; 0.05 nested.lock; 0.05 waiter.lock; 0.06 child.lock; 0.06 legacy.legacy.released; 0.10 
legacy.lock; 0.11 signal.lock; 0.36 kc; 0.37 c; 0.37 q; 0.39 w; 0.40 to; 0.42 s-TERM; 0.49 got-TERM; 0.65 n1; 
0.76 s-INT; 1.15 got-INT; 3.10 km; 9.89 s-HUP; 9.90 w-ok; 9.93 got-HUP; 10.03 ka; 10.33 s-last; 10.40 kd; 
11.39 tty; 11.42 l-ok; 11.66 l; 12.27 tty.rc; 12.72 legacy.legacy; 
```

"The next caller waits for the surviving command": the survivor lasts 3 s, and the next caller was launched 2.74 s after it started (0.4 to 0.6 s in the other passes). It then found the survivor already dead (`ka` = 1), so it had nothing to wait for. No overlap. The timeout and TERM checks are time limits crossed in the same gap; neither command ran.

Pass 3, one failure: named pipe in the folder, 7 s for a limit of 4. The first message is already the "gave up" one, 5.5 s after the start, so the first look at the lock alone took longer than the 2 s allowed. The folder is not read any more. What slowed it was not recorded.

## After merging develop

54bccf1c is 0aebb082 plus develop (d2021596). `CLAUDE.md` and `scripts/heavy.sh` are identical in both. `merged-54bccf1c*`: one full pass of the 60 checks on 54bccf1c, 60 ok, load 18 before and 63 after. The other passes, the 120 repeats and the hand-over figures ran on 0aebb082.
