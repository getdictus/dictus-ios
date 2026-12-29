#!/bin/bash
# Not heavy: only notes, every 30 s, whether Dictus still runs. Touches nothing.
. $HOME/.t3/scratch/dictus-1393/round5/common.sh; exec > $P/wait.txt 2>&1
end=$(($(cat $P/background.at)+690)); say "wait starts, Dictus pid [$(micapp)]"
while [ $(date +%s) -lt $end ]; do say "pid [$(micapp)]"; sleep 30; done; say "wait over"
