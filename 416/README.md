# #416 / PR #1252: waveform display link, before and after

Simulator « Dictus 416 » (iPhone 17, iOS 26.5), 2026-12-14. Text only.

## Harness

`harness/` is a tiny iOS app that compiles `DictusKeyboard/Views/KeyboardWaveformView.swift`
**unmodified** against a stand-in `DictusCore` module. That module holds the real
`ProcessingWaveform.swift`, `WaveformAnimation.swift` and `DictationStatus.swift`, copied from
the repo into `harness/core/` when you run it. `PersistentLog` and `Color.dictusGradientStart`
are stubbed in `Stubs.swift`.

Scenario (`main.swift`):

1. Host the view in a window, then call `sync(status: .recording, isVisible: true)`.
2. Remove the view from the window **without** calling `sync(isVisible: false)`.
3. After 1 s, read `renderTick`, the link (by reflection), and weak references to the host and its view.
4. Attach a new view, which must animate again, then close normally.

```sh
cp DictusCore/Sources/DictusCore/{ProcessingWaveform,DictationStatus}.swift \
   DictusCore/Sources/DictusCore/Design/WaveformAnimation.swift 416/harness/core/
416/harness/run.sh <path to KeyboardWaveformView.swift> <label> <simulator udid>
```

## Result

| | ticks in the 1 s after the view left | link after 1 s | host and view freed | ticks after reattach (0.5 s) |
| --- | --- | --- | --- | --- |
| develop cc1ae906 | 61 | live | yes | 32 |
| fix 328712c3 | 1 | nil (`displayLinkStopped … visible=true attachedViews=0`) | yes | 30 |

On develop the link never kept the view alive; it kept the singleton driver ticking at 60 Hz with
nothing to draw. Full output: `before-develop-cc1ae906.txt`, `after-328712c3.txt`.
