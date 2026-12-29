#!/bin/bash
# all.sh: compiles the bench on this head, then replays the frozen inputs on both lists.
S=<scratch>; cd <worktree>; U=$(cat $S/udid); B=build/keyboard-bench/bin
REL="--spatial --apple-dictionary --capital-i --contractions --elision-letter --french-everyday"
tools/keyboard-bench/run.sh --udid $U --langs en-its --out $S/bench/out/build > /dev/null 2> $S/build-bench.log || { tail -5 $S/build-bench.log; exit 1; }
freeze() { (cd $S/bench && shasum -a 256 corpus/*.txt corpus/*.keys corpus/*.words corpus/*.lang runs/*.tsv); (cd $B && shasum -a 256 keyboard-bench *.hextm *_ngrams.dict fr_* de_frequency.json es_frequency.json); }
freeze > $S/inputs-start.sha256
for l in before after; do cp $S/lists/$l/en_frequency.json $S/lists/$l/en_spellcheck.dict $B/; (cd $B && shasum -a 256 en_frequency.json en_spellcheck.dict) > $S/lists-$l.sha256
bash $S/bench/bench.sh $l; bash $S/bench/bench2.sh $l; done
R="tools/keyboard-bench/run.sh --udid $U --corpus $S/ph --runs $S/ph --no-build --langs en-ph $REL"
$R --out $S/phout/en >/dev/null 2>&1; $R --layout azerty --out $S/phout/enaz >/dev/null 2>&1
freeze | cmp - $S/inputs-start.sha256 && echo "inputs unchanged"
diff <(grep '  \(corpus\|runs\)/\|hextm\|ngrams\|frequency\|spell' $S/inputs-start.sha256) <(grep -v keyboard-bench $S/proofs/bench/inputs-before-runs.sha256) && echo "inputs identical to 2026-12-24"
