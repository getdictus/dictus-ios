#!/bin/bash
# The same small programs that heavy.sh starts, with no lock at all.
a=$(date +%s); b=$(basename x); c=$(ps -o lstart= -p $$); d=$(readlink /tmp/none); perl -e 1; perl -MPOSIX=setsid -e 1; rm -f; /usr/bin/true
