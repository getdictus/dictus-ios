#!/bin/bash
. <scratch>/env.sh; cd <scratch>/watch; <scratch>/libs/microphone-watch > watch.txt & w=$!; trap 'kill $w; exit' TERM INT
while kill -0 $w 2>/dev/null; do p=$(apppid); echo "${p:-0}" > app.pid; sleep 0.5; done
