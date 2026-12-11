# #1220 evidence (#1215): a number after a numbering word, in digits
- Simulator, switch on, « L'issue numéro cinq. » injected as audio: Whisper Small and Parakeet v3 both already write « numéro 5 » themselves (01, 02, `unified-log.txt`), so the pass has nothing to convert and the new rule cannot be seen in a simulator dictation.
- No Debug setting injects a transcript as text, so no simulator run feeds the pass « numéro cinq » in words.
- The rule is proven by the unit tests on head `85540530`: `swift-test-SpokenNumbersTests.txt` (17 tests, 0 failures).
- A device with Cohere Nano can show it: on build 67 it wrote « l'issue numéro cinq » in words, which the rule now turns into « l'issue numéro 5 ».
