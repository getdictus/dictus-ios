#!/bin/bash
T=$(dirname "$0"); R=$T/../results
run() { python3 -I $T/study.py "$@" > "$R/$1-$2${3:+-$3}.log" 2>&1 || echo "FAIL $*"; }
export YOFF=-6.67
for z in top bottom edges; do run dictus-develop zones $z; done
run dictus-develop load
date +%T
