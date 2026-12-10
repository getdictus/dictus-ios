#!/bin/zsh
# Plays a playlist of dictus-test-voices clips, one per keypress (Mac plays, iPhone listens).
# usage: play.sh <playlist.txt>     paths in the playlist are relative to the corpus checkout
C=${C:-$HOME/dev/dictus-test-voices}
n=$(grep -c . "$1"); i=0
while read -r f; do
  [ -z "$f" ] && continue
  i=$((i + 1))
  [ -f "$C/$f" ] || { print "missing: $C/$f (git -C $C checkout main && git -C $C pull)"; exit 1; }
  print "[$i/$n] $f  -> start the dictation on the iPhone, then press Enter"
  read -r < /dev/tty
  sleep 1; afplay "$C/$f"; sleep 1.5
  afplay /System/Library/Sounds/Tink.aiff
  print "        stop the dictation, wait for the text, then Return in the note"
done < "$1"
print "done: $n clips"
