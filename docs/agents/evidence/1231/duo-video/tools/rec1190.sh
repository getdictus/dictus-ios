# rec1190.sh (sourced after lib.sh): rec_start <file> <display>; rec_stop. After #1161's rec.sh.
rec_start() { xcrun simctl io $U recordVideo --codec=h264 --display=$2 --force $1 2>$S/vid/rec.err & RECPID=$!
  for i in {1..40}; do grep -q "Recording started" $S/vid/rec.err 2>/dev/null && break; sleep 0.25; done; }
rec_stop() { kill -INT $RECPID; wait $RECPID 2>/dev/null; }
