import json, sys
# share of the bar (y 531-583, left of the mic) whose taps reach a slot
for f in sys.argv[1:]:
    r = json.load(open(f))['results']
    bar = [x for x in r if 531 <= x['y'] <= 583 and x['r'] != 'skipped']
    hit = [x for x in bar if x['r'] == 'text']
    print(f.split('/')[-1], f"{len(hit)}/{len(bar)} = {100*len(hit)/len(bar):.0f}%")
