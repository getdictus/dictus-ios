# Third review: four threads on 54bccf1c

M1 Pro, 16 GB, macOS 27.2. Final version: c267a229.

- `before-54bccf1c.txt` / `after-c267a229-script.txt`: the 18 new checks, 13 fail before, 0 after. The "after" run used the file committed as c267a229.
- `final*`, `survivor-*`: one full pass of the 78 checks on c267a229 (27 + 19 + 14 + 18), all ok, then the surviving child, 3 x 40, all good. No limit or older check was changed.
- **Forced window.** For "killed while writing cancelled", `guards-test.sh` makes a test copy of the script with a 2 s pause between opening the lock file and writing the record. The same edit is applied to both versions. The real script has no such pause.
- **Not forced.** "never empty" reads the real file without a pause while 40 TERMs arrive: empty or cut in 66 of 75533 reads before (207 of 28050 in an earlier run), 0 of 69248 after, 0 of 57280 in the final pass.
- `one-write.txt`: bash's `echo` makes one write(2) up to 1024 bytes. Past that it splits; the PID and the state are in the first part.
- `interrupted-ad7193f0*`: a series on a version that identified the lock by inode. Stopped on purpose with TERM because that design was replaced; no failure had been written.
