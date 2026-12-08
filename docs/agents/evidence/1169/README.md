# Evidence for #950: the space-bar trackpad study (PR #1169)

The study is `docs/research/950-spacebar-trackpad/README.md` in PR #1169. Measured 2026-12-08 on
an iPhone 17 simulator, iOS 27.2 (24B8117), Xcode 27.2, Dictus `develop` `d526f3bf`.

- `video/`: the six-gesture script (the 22/11 `demo.sh`, replayed with XCTest press-and-drag),
  Apple's keyboard and Dictus, in a native UITextView (`host`) and in Safari's `<textarea>`.
- `frames/`: what the keys show mid-drag (one frame every 0.3 s from 0.4 s into the slow left
  drag), and one full-resolution crop of the caret mid-drag per keyboard.
- `runs/<keyboard>-<host>-<kind>/`: `script.json` (the steps the runner played), `results.jsonl`
  (one line per step: the caret readout `R:<field> <start>-<end> len=<n> «context»` and, after
  each gesture, the host's selection-change log `L:<ms>:<offset> …`), and a screenshot after each
  gesture (402 pt wide). Kinds: `six`, `speed`, `edges`, `hold`, `oneline`, `second`.
  `dictus-safari-second/results.jsonl` holds two runs (the jump reproduced).
- `harness/`: the scratch XCUITest runner (`probe/`, `run.sh`), the gesture generator (`gen.py`),
  the per-host loops (`measure.sh` for Safari, `measure-host.sh` for the native host), the
  Safari page (`page.html`), and the frame tools (`tools/`). Not part of Dictus.
