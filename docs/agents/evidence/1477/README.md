# #1475: a letter waiting for the next key

- `iphone-before-after.png`: bubble of « j », accent menus of « n » and « e », on develop (`74a0c3faa`) and on the fix (`0de1c1c2f`). Keyboard area: 0 pixel different.
- `ipad-before-after.png`: « j » held, then the accent menu of « e », in an iPad app (Host) and in an iPhone-only app (HostPhone).
- `counts/pairs.txt`: the two-finger series. « en attente » = the second letter shows only with the next key; « ok » = at once; « écart réel » = measured gap between the two landings.
- `counts/checks.txt`: what the field held at each read, per check. « (vide) » = empty. `lettre-coincee` ran on develop.
- `counts/red.txt`, `counts/green.txt`: the new test before and after the fix.
- `scripts/`: the injector (`hid.m`; `hid2.m` adds moving fingers), the host app and the series. `<scratch>` and `<worktree>` replace local folders.
