#!/bin/zsh
# fresh.sh: restart the probe and the keyboard extension, wait for the keyboard to settle.
xcrun simctl terminate A3AA8038-BA7F-4E73-B5D0-60F506CBC397 study.kbprobe 2>/dev/null
pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep A3AA8038-BA7F-4E73-B5D0-60F506CBC397 | awk '{print $1}'); [ -n "$pid" ] && kill $pid
sleep 1
echo "MARK $(date +%H:%M:%S.000) $*" >> /private/tmp/claude-501/-Users-pierre--t3-worktrees-dictus-study-785-keyboard-ipho-b93cdb382680451c/7b71dba4-3a45-4ddb-af67-8c87979ec458/scratchpad/run/marks.log
xcrun simctl launch A3AA8038-BA7F-4E73-B5D0-60F506CBC397 study.kbprobe ${PROBE_ARGS:-} >/dev/null
sleep 6
