# rec.sh (sourced after duo.sh): rec_start <file> <display>; rec_stop
rec_start() { xcrun simctl io $U recordVideo --codec=h264 --display=$2 --force $1 2>$B/t/rec.err & RECPID=$!
  for i in {1..40}; do grep -q "Recording started" $B/t/rec.err 2>/dev/null && break; sleep 0.25; done; }
rec_stop() { kill -INT $RECPID; wait $RECPID 2>/dev/null; }
