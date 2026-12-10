"""Turn one iPhone test run into bench rows that score.py and score_multi.py read.

usage: notes_to_rows.py <engine label> <playlist.txt> <note.txt> <dictus-logs.txt> <model id> > rows.tsv

note.txt: the note's plain text, one dictation per line, in playlist order (the first line,
the note's title, is skipped). dictus-logs.txt: the app's "Exporter les logs" file; the last
N `transcriptionPerformance model=<model id>` lines give each dictation's audio and
transcription time, N being the playlist length.
"""
import re, sys
label, playlist, note, log, model = sys.argv[1:6]
files = [l.strip() for l in open(playlist) if l.strip()]
lines = [l.strip() for l in open(note, encoding="utf-8").read().splitlines()[1:] if l.strip()]
if len(lines) != len(files):
    sys.exit(f"{len(lines)} dictations in the note, {len(files)} clips in the playlist: fix the note first")
perf = re.findall(rf"transcriptionPerformance model={re.escape(model)} audioMs=(\d+) transcribeMs=(\d+)", open(log, encoding="utf-8").read())[-len(files):]
if len(perf) < len(files):
    print(f"warning: {len(perf)} timing lines for {len(files)} clips; times left empty", file=sys.stderr)
    perf = [("0", "0")] * (len(files) - len(perf)) + perf
print("engine\trun\tpass\tfile\tlanguage\taudio_s\tseconds\tpeak_mb\tafter_mb\ttext")
for f, text, (audio, ms) in zip(files, lines, perf):
    lang = f.split("/")[-1][:2]
    print(f"{label}\tcached\twarm\t{f}\t{lang}\t{int(audio)/1000:.3f}\t{int(ms)/1000:.3f}\t0\t0\t{text}")
