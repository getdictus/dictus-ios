#!/bin/bash
U=$1; S=$2; TAG=$3
xcrun simctl terminate $U solutions.pivi.design783 >/dev/null 2>&1
sleep 0.5
C=$(xcrun simctl get_app_container $U solutions.pivi.design783 data)
rm -f $C/Documents/probe-*.json
xcrun simctl launch $U solutions.pivi.design783 -screen $S >/dev/null
sleep 4
mkdir -p /tmp/iris-design783/measures
for f in $C/Documents/probe-*.json; do python3 -c "
import json;d=json.load(open('$f'));print('$TAG', json.dumps(d,sort_keys=True))" >> /tmp/iris-design783/measures/all.jsonl; done
