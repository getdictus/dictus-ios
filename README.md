# Proofs for PR #1372 (English word list, #1147)

- `bench/before`, `bench/after`: `tools/keyboard-bench` reports, same taps, same binary, only `en_frequency.json` and `en_spellcheck.dict` differ. iPhone 17 simulator, iOS 26.5. `mono` English, `bil` English with French on, `pair` French/English, `fr` French, `learned` learned words, `tato1-4` 600 Tatoeba sentences.
- `bench/word-by-word.txt`: totals and every word whose result changed (columns: change, run, corpus, sentence, meant, typed, before, after). `bench/cmp.py` made it.
- `votes-before.tsv`, `votes-after.tsv`: the language detector's vote on 138 words.
- `count-log.txt`: the counting run. Every shard's SHA-256 is checked by the script.
- `swift-test-tail.txt`, `licences.png`, `licences-entries.txt`.

The `en-tato*.txt` sentences come from Tatoeba (https://tatoeba.org), CC BY 2.0, by its contributors.
