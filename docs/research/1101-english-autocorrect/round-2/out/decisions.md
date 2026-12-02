## C develop Release

- **10** `were` → `Were` (meant We're, missed)
    TJ WORD #60 typed="Were" prev=nil final="Were" outcome=kept by=space previews=4
    TJ WHY #60 AUTOCORRECT-SKIP word="Were" reason=already-valid

- **27** `stor` → `stor` (meant store, missed)
    TJ WORD #171 typed="stor" prev="the" final="stor" outcome=kept by=space previews=4
    TJ WHY #171 AUTOCORRECT-SKIP word="stor" reason=already-valid

- **28** `gme` → `the` (meant game, miscorrected)
    TJ WORD #177 typed="gme" prev="The" final="the" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #177 TRIE-CANDIDATES word="gme" winner="the" ranked=["the"(cost=1.13 freq=65535 ctx=0), "gem"(cost=0.35 freq=42926 ctx=0), "me"(cost=1.00 freq=55348 ctx=0), "gmt"(cost=0.80 freq=49070 ctx=0), "game"(cost=1.00 freq=52837 ctx=0)]
    TJ WHY #177 AUTOCORRECT branch=trie orig="gme" corr="the" prev="The"

- **30** `mil` → `mil` (meant milk, missed)
    TJ WORD #191 typed="mil" prev="some" final="mil" outcome=kept by=space previews=3
    TJ WHY #191 AUTOCORRECT-SKIP word="mil" reason=already-valid

- **51** `cat` → `cat` (meant car, missed)
    TJ WORD #323 typed="cat" prev="the" final="cat" outcome=kept by=space previews=3
    TJ WHY #323 AUTOCORRECT-SKIP word="cat" reason=already-valid

- **52** `dig` → `dig` (meant dog, missed)
    TJ WORD #328 typed="dig" prev="the" final="dig" outcome=kept by=space previews=3
    TJ WHY #328 AUTOCORRECT-SKIP word="dig" reason=already-valid

- **60** `of` → `of` (meant if, missed)
    TJ WORD #368 typed="of" prev="me" final="of" outcome=kept by=space previews=2
    TJ WHY #368 AUTOCORRECT-SKIP word="of" reason=already-valid

- **61** `out` → `out` (meant our, missed)
    TJ WORD #374 typed="out" prev="on" final="out" outcome=kept by=space previews=3
    TJ WHY #374 AUTOCORRECT-SKIP word="out" reason=already-valid

- **65** `t` → `t` (meant to, missed)
    TJ WORD #391 typed="t" prev="Talk" final="t" outcome=kept by=space previews=1
    TJ WHY #391 AUTOCORRECT-SKIP word="t" reason=already-valid

- **66** `n` → `n` (meant in, missed)
    TJ WORD #396 typed="n" prev="lives" final="n" outcome=kept by=space previews=1
    TJ WHY #396 AUTOCORRECT-SKIP word="n" reason=already-valid

- **67** `f` → `f` (meant of, missed)
    TJ WORD #401 typed="f" prev="lot" final="f" outcome=kept by=space previews=1
    TJ WHY #401 AUTOCORRECT-SKIP word="f" reason=already-valid

- **68** `o` → `o` (meant on, missed)
    TJ WORD #407 typed="o" prev="it" final="o" outcome=kept by=space previews=1
    TJ WHY #407 AUTOCORRECT-SKIP word="o" reason=already-valid

- **71** `were` → `Were` (meant We're, missed)
    TJ WORD #419 typed="Were" prev=nil final="Were" outcome=kept by=space previews=4
    TJ WHY #419 AUTOCORRECT-SKIP word="Were" reason=already-valid

- **82** `boba` → `bons` (meant boba, broken)
    TJ WORD #486 typed="boba" prev="The" final="bons" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.en previews=4
    TJ WHY #486 AUTOCORRECT-SKIP word="boba" reason=apple-dictionary
    TJ WHY #486 TRIE-CANDIDATES word="boba" winner="bons" ranked=["bons"(cost=0.80 freq=38617 ctx=0), "bon"(cost=1.40 freq=49085 ctx=0), "bois"(cost=1.40 freq=42887 ctx=0), "nova"(cost=0.80 freq=24982 ctx=0), "bond"(cost=1.20 freq=29647 ctx=0)]
    TJ WHY #486 AUTOCORRECT branch=trie orig="boba" corr="bons" prev="The"
    TJ WHY #486 AUTOCORRECT branch=bilingual.otherFixes.en orig="boba" corr="bons" prev="The"

- **83** `airfryer` → `hairdryer` (meant airfryer, broken)
    TJ WORD #491 typed="airfryer" prev="The" final="hairdryer" outcome=autocorrected by=space branch=trie previews=13
    TJ WHY #491 TRIE-CANDIDATES word="airfryer" winner="hairdryer" ranked=["hairdryer"(cost=1.40 freq=38960 ctx=0)]
    TJ WHY #491 AUTOCORRECT branch=trie orig="airfryer" corr="hairdryer" prev="The"

- **86** `tbh` → `Tu` (meant tbh, broken)
    TJ WORD #503 typed="Tbh" prev=nil final="Tu" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.en previews=3
    TJ WHY #503 AUTOCORRECT-SKIP word="Tbh" reason=apple-dictionary
    TJ WHY #503 TRIE-CANDIDATES word="Tbh" winner="tu" ranked=["tu"(cost=1.50 freq=61228 ctx=0), "ton"(cost=1.45 freq=51818 ctx=0), "toi"(cost=1.81 freq=53487 ctx=0), "thé"(cost=1.45 freq=38339 ctx=0), "tôt"(cost=1.64 freq=41654 ctx=0)]
    TJ WHY #503 AUTOCORRECT branch=trie orig="Tbh" corr="Tu" prev=nil
    TJ WHY #503 AUTOCORRECT branch=bilingual.otherFixes.en orig="Tbh" corr="Tu" prev=nil

- **86** `dont` → `dont` (meant don't, missed)
    TJ WORD #505 typed="dont" prev="I" final="dont" outcome=kept by=space branch=language-override,bilingual.keptOtherWord.en previews=4
    TJ WHY #505 AUTOCORRECT branch=language-override orig="dont" corr="don't" prev="I"
    TJ WHY #505 AUTOCORRECT branch=bilingual.keptOtherWord.en orig="dont" corr="dont" prev="I"

- **87** `ngl` → `nul` (meant ngl, broken)
    TJ WORD #512 typed="ngl" prev="late" final="nul" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.en previews=3
    TJ WHY #512 AUTOCORRECT-SKIP word="ngl" reason=apple-dictionary
    TJ WHY #512 TRIE-CANDIDATES word="ngl" winner="nul" ranked=["nul"(cost=0.81 freq=34696 ctx=0), "mal"(cost=1.40 freq=46875 ctx=0), "ni"(cost=1.64 freq=47277 ctx=0), "nom"(cost=1.72 freq=47322 ctx=0), "bel"(cost=1.38 freq=35664 ctx=0)]
    TJ WHY #512 AUTOCORRECT branch=trie orig="ngl" corr="nul" prev="late"
    TJ WHY #512 AUTOCORRECT branch=bilingual.otherFixes.en orig="ngl" corr="nul" prev="late"

- **90** `idk` → `Ici` (meant idk, broken)
    TJ WORD #523 typed="Idk" prev=nil final="Ici" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.en previews=3
    TJ WHY #523 AUTOCORRECT-SKIP word="Idk" reason=apple-dictionary
    TJ WHY #523 TRIE-CANDIDATES word="Idk" winner="ici" ranked=["ici"(cost=0.86 freq=53332 ctx=0), "il"(cost=1.40 freq=62281 ctx=0), "du"(cost=1.64 freq=57871 ctx=0), "dit"(cost=1.70 freq=54298 ctx=0), "ok"(cost=1.40 freq=42730 ctx=0)]
    TJ WHY #523 AUTOCORRECT branch=trie orig="Idk" corr="Ici" prev=nil
    TJ WHY #523 AUTOCORRECT branch=bilingual.otherFixes.en orig="Idk" corr="Ici" prev=nil

- **93** `brb` → `Ben` (meant brb, broken)
    TJ WORD #538 typed="Brb" prev=nil final="Ben" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.en previews=3
    TJ WHY #538 AUTOCORRECT-SKIP word="Brb" reason=apple-dictionary
    TJ WHY #538 TRIE-CANDIDATES word="Brb" winner="ben" ranked=["ben"(cost=0.80 freq=37505 ctx=0), "bon"(cost=1.40 freq=49085 ctx=0), "bec"(cost=1.20 freq=31098 ctx=0), "bel"(cost=1.40 freq=35664 ctx=0), "bru"(cost=0.94 freq=23021 ctx=0)]
    TJ WHY #538 AUTOCORRECT branch=trie orig="Brb" corr="Ben" prev=nil
    TJ WHY #538 AUTOCORRECT branch=bilingual.otherFixes.en orig="Brb" corr="Ben" prev=nil

- **94** `hry` → `Try` (meant Hey, miscorrected)
    TJ WORD #543 typed="Hry" prev=nil final="Try" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #543 TRIE-CANDIDATES word="Hry" winner="try" ranked=["hey"(cost=0.40 freq=47056 ctx=0), "try"(cost=0.64 freq=50954 ctx=0), "hrt"(cost=0.40 freq=37405 ctx=0), "gry"(cost=0.40 freq=37075 ctx=0), "hwy"(cost=0.80 freq=43303 ctx=0)]
    TJ WHY #543 AUTOCORRECT branch=trie orig="Hry" corr="Try" prev=nil

- **97** `wagged` → `danger` (meant wagged, broken)
    TJ WORD #558 typed="wagged" prev="dog" final="danger" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.en previews=8
    TJ WHY #558 AUTOCORRECT-SKIP word="wagged" reason=apple-dictionary
    TJ WHY #558 TRIE-CANDIDATES word="wagged" winner="danger" ranked=["danger"(cost=1.86 freq=38788 ctx=0), "sages"(cost=1.81 freq=29032 ctx=0), "saches"(cost=1.93 freq=31499 ctx=0), "sabres"(cost=1.90 freq=23338 ctx=0), "dattes"(cost=1.86 freq=21248 ctx=0)]
    TJ WHY #558 AUTOCORRECT branch=trie orig="wagged" corr="danger" prev="dog"
    TJ WHY #558 AUTOCORRECT branch=bilingual.otherFixes.en orig="wagged" corr="danger" prev="dog"

- **115** `texted` → `textes` (meant texted, broken)
    TJ WORD #676 typed="texted" prev="He" final="textes" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.en previews=6
    TJ WHY #676 AUTOCORRECT-SKIP word="texted" reason=apple-dictionary
    TJ WHY #676 TRIE-CANDIDATES word="texted" winner="textes" ranked=["textes"(cost=0.40 freq=28497 ctx=0), "rester"(cost=1.35 freq=44641 ctx=0), "texte"(cost=1.00 freq=33620 ctx=0), "gestes"(cost=1.26 freq=36069 ctx=0), "restes"(cost=1.25 freq=35625 ctx=0)]
    TJ WHY #676 AUTOCORRECT branch=trie orig="texted" corr="textes" prev="He"
    TJ WHY #676 AUTOCORRECT branch=bilingual.otherFixes.en orig="texted" corr="textes" prev="He"

- **118** `its` → `It's` (meant Its, broken)
    TJ WORD #691 typed="Its" prev=nil final="It's" outcome=autocorrected by=space branch=contextual-contraction previews=3
    TJ WHY #691 AUTOCORRECT branch=contextual-contraction orig="Its" corr="It's" prev=nil

- **119** `hell` → `He'll` (meant Hell, broken)
    TJ WORD #697 typed="Hell" prev=nil final="He'll" outcome=autocorrected by=space branch=context-choice previews=4
    TJ WHY #697 AUTOCORRECT-SKIP word="Hell" reason=already-valid
    TJ WHY #697 AUTOCORRECT branch=context-choice orig="Hell" corr="He'll" prev=nil

## C-mono

- **10** `were` → `Were` (meant We're, missed)
    TJ WORD #60 typed="Were" prev=nil final="Were" outcome=kept by=space previews=4
    TJ WHY #60 AUTOCORRECT-SKIP word="Were" reason=already-valid

- **27** `stor` → `stor` (meant store, missed)
    TJ WORD #171 typed="stor" prev="the" final="stor" outcome=kept by=space previews=4
    TJ WHY #171 AUTOCORRECT-SKIP word="stor" reason=already-valid

- **28** `gme` → `the` (meant game, miscorrected)
    TJ WORD #177 typed="gme" prev="The" final="the" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #177 TRIE-CANDIDATES word="gme" winner="the" ranked=["the"(cost=1.13 freq=65535 ctx=0), "gem"(cost=0.35 freq=42926 ctx=0), "me"(cost=1.00 freq=55348 ctx=0), "gmt"(cost=0.80 freq=49070 ctx=0), "game"(cost=1.00 freq=52837 ctx=0)]
    TJ WHY #177 AUTOCORRECT branch=trie orig="gme" corr="the" prev="The"

- **30** `mil` → `mil` (meant milk, missed)
    TJ WORD #191 typed="mil" prev="some" final="mil" outcome=kept by=space previews=3
    TJ WHY #191 AUTOCORRECT-SKIP word="mil" reason=already-valid

- **48** `hym` → `hym` (meant gym, missed)
    TJ WORD #302 typed="hym" prev="the" final="hym" outcome=kept by=space previews=3
    TJ WHY #302 AUTOCORRECT-SKIP word="hym" reason=apple-dictionary

- **51** `cat` → `cat` (meant car, missed)
    TJ WORD #323 typed="cat" prev="the" final="cat" outcome=kept by=space previews=3
    TJ WHY #323 AUTOCORRECT-SKIP word="cat" reason=already-valid

- **52** `dig` → `dig` (meant dog, missed)
    TJ WORD #328 typed="dig" prev="the" final="dig" outcome=kept by=space previews=3
    TJ WHY #328 AUTOCORRECT-SKIP word="dig" reason=already-valid

- **60** `of` → `of` (meant if, missed)
    TJ WORD #368 typed="of" prev="me" final="of" outcome=kept by=space previews=2
    TJ WHY #368 AUTOCORRECT-SKIP word="of" reason=already-valid

- **61** `out` → `out` (meant our, missed)
    TJ WORD #374 typed="out" prev="on" final="out" outcome=kept by=space previews=3
    TJ WHY #374 AUTOCORRECT-SKIP word="out" reason=already-valid

- **65** `t` → `t` (meant to, missed)
    TJ WORD #391 typed="t" prev="Talk" final="t" outcome=kept by=space previews=1
    TJ WHY #391 AUTOCORRECT-SKIP word="t" reason=already-valid

- **66** `n` → `n` (meant in, missed)
    TJ WORD #396 typed="n" prev="lives" final="n" outcome=kept by=space previews=1
    TJ WHY #396 AUTOCORRECT-SKIP word="n" reason=already-valid

- **67** `f` → `f` (meant of, missed)
    TJ WORD #401 typed="f" prev="lot" final="f" outcome=kept by=space previews=1
    TJ WHY #401 AUTOCORRECT-SKIP word="f" reason=already-valid

- **68** `o` → `o` (meant on, missed)
    TJ WORD #407 typed="o" prev="it" final="o" outcome=kept by=space previews=1
    TJ WHY #407 AUTOCORRECT-SKIP word="o" reason=already-valid

- **71** `were` → `Were` (meant We're, missed)
    TJ WORD #419 typed="Were" prev=nil final="Were" outcome=kept by=space previews=4
    TJ WHY #419 AUTOCORRECT-SKIP word="Were" reason=already-valid

- **83** `airfryer` → `hairdryer` (meant airfryer, broken)
    TJ WORD #491 typed="airfryer" prev="The" final="hairdryer" outcome=autocorrected by=space branch=trie previews=13
    TJ WHY #491 TRIE-CANDIDATES word="airfryer" winner="hairdryer" ranked=["hairdryer"(cost=1.40 freq=38960 ctx=0)]
    TJ WHY #491 AUTOCORRECT branch=trie orig="airfryer" corr="hairdryer" prev="The"

- **94** `hry` → `Try` (meant Hey, miscorrected)
    TJ WORD #543 typed="Hry" prev=nil final="Try" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #543 TRIE-CANDIDATES word="Hry" winner="try" ranked=["hey"(cost=0.40 freq=47056 ctx=0), "try"(cost=0.64 freq=50954 ctx=0), "hrt"(cost=0.40 freq=37405 ctx=0), "gry"(cost=0.40 freq=37075 ctx=0), "hwy"(cost=0.80 freq=43303 ctx=0)]
    TJ WHY #543 AUTOCORRECT branch=trie orig="Hry" corr="Try" prev=nil

- **118** `its` → `It's` (meant Its, broken)
    TJ WORD #691 typed="Its" prev=nil final="It's" outcome=autocorrected by=space branch=contextual-contraction previews=3
    TJ WHY #691 AUTOCORRECT branch=contextual-contraction orig="Its" corr="It's" prev=nil

- **119** `hell` → `He'll` (meant Hell, broken)
    TJ WORD #697 typed="Hell" prev=nil final="He'll" outcome=autocorrected by=space branch=context-choice previews=4
    TJ WHY #697 AUTOCORRECT-SKIP word="Hell" reason=already-valid
    TJ WHY #697 AUTOCORRECT branch=context-choice orig="Hell" corr="He'll" prev=nil

## B build 47

- **5** `wont` → `wont` (meant won't, missed)
    TJ WORD #28 typed="wont" prev="He" final="wont" outcome=kept by=space previews=4
    TJ WHY #28 AUTOCORRECT-SKIP word="wont" reason=already-valid

- **7** `id` → `Id` (meant I'd, missed)
    TJ WORD #42 typed="Id" prev=nil final="Id" outcome=kept by=space previews=2
    TJ WHY #42 AUTOCORRECT-SKIP word="Id" reason=already-valid

- **9** `well` → `Well` (meant We'll, missed)
    TJ WORD #54 typed="Well" prev=nil final="Well" outcome=kept by=space previews=4
    TJ WHY #54 AUTOCORRECT-SKIP word="Well" reason=already-valid

- **10** `were` → `Were` (meant We're, missed)
    TJ WORD #60 typed="Were" prev=nil final="Were" outcome=kept by=space previews=4
    TJ WHY #60 AUTOCORRECT-SKIP word="Were" reason=already-valid

- **11** `lets` → `Lets` (meant Let's, missed)
    TJ WORD #66 typed="Lets" prev=nil final="Lets" outcome=kept by=space previews=4
    TJ WHY #66 AUTOCORRECT-SKIP word="Lets" reason=already-valid

- **17** `its` → `its` (meant it's, missed)
    TJ WORD #104 typed="its" prev="think" final="its" outcome=kept by=space previews=3
    TJ WHY #104 AUTOCORRECT-SKIP word="its" reason=already-valid

- **19** `well` → `well` (meant we'll, missed)
    TJ WORD #115 typed="well" prev="Maybe" final="well" outcome=kept by=space previews=4
    TJ WHY #115 AUTOCORRECT-SKIP word="well" reason=already-valid

- **22** `shell` → `shell` (meant she'll, missed)
    TJ WORD #133 typed="shell" prev="sure" final="shell" outcome=kept by=space previews=6
    TJ WHY #133 AUTOCORRECT-SKIP word="shell" reason=already-valid

- **27** `stor` → `stor` (meant store, missed)
    TJ WORD #171 typed="stor" prev="the" final="stor" outcome=kept by=space previews=4
    TJ WHY #171 AUTOCORRECT-SKIP word="stor" reason=already-valid

- **28** `gme` → `the` (meant game, miscorrected)
    TJ WORD #177 typed="gme" prev="The" final="the" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #177 TRIE-CANDIDATES word="gme" winner="the" ranked=["the"(cost=1.13 freq=65535 ctx=0), "me"(cost=1.00 freq=55348 ctx=0), "gmt"(cost=0.80 freq=49070 ctx=0), "game"(cost=1.00 freq=52837 ctx=0), "gem"(cost=0.70 freq=42926 ctx=0)]
    TJ WHY #177 AUTOCORRECT branch=trie orig="gme" corr="the" prev="The"

- **30** `mil` → `mil` (meant milk, missed)
    TJ WORD #191 typed="mil" prev="some" final="mil" outcome=kept by=space previews=3
    TJ WHY #191 AUTOCORRECT-SKIP word="mil" reason=already-valid

- **33** `waht` → `Want` (meant What, miscorrected)
    TJ WORD #207 typed="Waht" prev=nil final="Want" outcome=autocorrected by=space branch=trie previews=5
    TJ WHY #207 TRIE-CANDIDATES word="Waht" winner="want" ranked=["want"(cost=0.45 freq=53195 ctx=0), "what"(cost=0.70 freq=56337 ctx=0), "wait"(cost=0.81 freq=47999 ctx=0), "watt"(cost=0.64 freq=43676 ctx=0), "wang"(cost=0.86 freq=43155 ctx=0)]
    TJ WHY #207 AUTOCORRECT branch=trie orig="Waht" corr="Want" prev=nil

- **44** `funn` → `funn` (meant fun, missed)
    TJ WORD #278 typed="funn" prev="of" final="funn" outcome=offered by=space previews=5
    TJ WHY #278 TRIE-CANDIDATES word="funn" kept ranked=["dunn"(cost=0.40 freq=41699 ctx=0), "finn"(cost=0.40 freq=39852 ctx=0), "gunn"(cost=0.40 freq=38776 ctx=0), "fun"(cost=1.00 freq=50806 ctx=0), "funk"(cost=0.72 freq=43161 ctx=0)]
    TJ WHY #278 AUTOCORRECT-SKIP word="funn" reason=ambiguous-candidates

- **46** `cofee` → `cofee` (meant coffee, missed)
    TJ WORD #286 typed="cofee" prev="The" final="cofee" outcome=offered by=space previews=8
    TJ WHY #286 TRIE-CANDIDATES word="cofee" kept ranked=["cover"(cost=0.85 freq=50429 ctx=0), "codes"(cost=0.90 freq=47663 ctx=0), "coffee"(cost=1.00 freq=48208 ctx=0), "coded"(cost=0.81 freq=41963 ctx=0), "code"(cost=1.40 freq=53104 ctx=0)]
    TJ WHY #286 AUTOCORRECT-SKIP word="cofee" reason=ambiguous-candidates

- **47** `hapy` → `Hapy` (meant Happy, missed)
    TJ WORD #290 typed="Hapy" prev=nil final="Hapy" outcome=offered by=space previews=5
    TJ WHY #290 TRIE-CANDIDATES word="Hapy" kept ranked=["happy"(cost=1.00 freq=49336 ctx=0), "halt"(cost=0.90 freq=40910 ctx=0), "half"(cost=1.31 freq=50180 ctx=0), "gay"(cost=1.40 freq=52003 ctx=0), "hay"(cost=1.00 freq=42712 ctx=0)]
    TJ WHY #290 AUTOCORRECT-SKIP word="Hapy" reason=ambiguous-candidates

- **47** `its` → `its` (meant it's, missed)
    TJ WORD #293 typed="its" prev="hope" final="its" outcome=kept by=space previews=3
    TJ WHY #293 AUTOCORRECT-SKIP word="its" reason=already-valid

- **51** `cat` → `cat` (meant car, missed)
    TJ WORD #323 typed="cat" prev="the" final="cat" outcome=kept by=space previews=3
    TJ WHY #323 AUTOCORRECT-SKIP word="cat" reason=already-valid

- **52** `dig` → `dig` (meant dog, missed)
    TJ WORD #328 typed="dig" prev="the" final="dig" outcome=kept by=space previews=3
    TJ WHY #328 AUTOCORRECT-SKIP word="dig" reason=already-valid

- **57** `ro` → `ro` (meant to, missed)
    TJ WORD #351 typed="ro" prev="want" final="ro" outcome=kept by=space previews=2
    TJ WHY #351 AUTOCORRECT-SKIP word="ro" reason=already-valid

- **58** `st` → `st` (meant at, missed)
    TJ WORD #358 typed="st" prev="he" final="st" outcome=kept by=space previews=2
    TJ WHY #358 AUTOCORRECT-SKIP word="st" reason=already-valid

- **59** `jn` → `jn` (meant in, missed)
    TJ WORD #363 typed="jn" prev="it" final="jn" outcome=kept by=space previews=2
    TJ WHY #363 AUTOCORRECT-SKIP word="jn" reason=already-valid

- **60** `of` → `of` (meant if, missed)
    TJ WORD #368 typed="of" prev="me" final="of" outcome=kept by=space previews=2
    TJ WHY #368 AUTOCORRECT-SKIP word="of" reason=already-valid

- **61** `out` → `out` (meant our, missed)
    TJ WORD #374 typed="out" prev="on" final="out" outcome=kept by=space previews=3
    TJ WHY #374 AUTOCORRECT-SKIP word="out" reason=already-valid

- **62** `ia` → `ia` (meant is, missed)
    TJ WORD #377 typed="ia" prev="Who" final="ia" outcome=kept by=space previews=2
    TJ WHY #377 AUTOCORRECT-SKIP word="ia" reason=already-valid

- **63** `fo` → `fo` (meant do, missed)
    TJ WORD #381 typed="fo" prev="What" final="fo" outcome=kept by=space previews=2
    TJ WHY #381 AUTOCORRECT-SKIP word="fo" reason=already-valid

- **65** `t` → `t` (meant to, missed)
    TJ WORD #391 typed="t" prev="Talk" final="t" outcome=kept by=space previews=1
    TJ WHY #391 AUTOCORRECT-SKIP word="t" reason=already-valid

- **66** `n` → `n` (meant in, missed)
    TJ WORD #396 typed="n" prev="lives" final="n" outcome=kept by=space previews=1
    TJ WHY #396 AUTOCORRECT-SKIP word="n" reason=already-valid

- **67** `f` → `f` (meant of, missed)
    TJ WORD #401 typed="f" prev="lot" final="f" outcome=kept by=space previews=1
    TJ WHY #401 AUTOCORRECT-SKIP word="f" reason=already-valid

- **68** `o` → `o` (meant on, missed)
    TJ WORD #407 typed="o" prev="it" final="o" outcome=kept by=space previews=1
    TJ WHY #407 AUTOCORRECT-SKIP word="o" reason=already-valid

- **71** `were` → `Were` (meant We're, missed)
    TJ WORD #419 typed="Were" prev=nil final="Were" outcome=kept by=space previews=4
    TJ WHY #419 AUTOCORRECT-SKIP word="Were" reason=already-valid

- **73** `venmo` → `venom` (meant Venmo, broken)
    TJ WORD #433 typed="venmo" prev="you" final="venom" outcome=autocorrected by=space branch=trie previews=7
    TJ WHY #433 TRIE-CANDIDATES word="venmo" winner="venom" ranked=["venom"(cost=0.70 freq=39677 ctx=0), "demo"(cost=1.72 freq=46344 ctx=0), "enom"(cost=1.70 freq=41905 ctx=0), "banjo"(cost=1.65 freq=39759 ctx=0), "nemo"(cost=1.70 freq=39464 ctx=0)]
    TJ WHY #433 AUTOCORRECT branch=trie orig="venmo" corr="venom" prev="you"

- **74** `lets` → `Lets` (meant Let's, missed)
    TJ WORD #438 typed="Lets" prev=nil final="Lets" outcome=kept by=space previews=4
    TJ WHY #438 AUTOCORRECT-SKIP word="Lets" reason=already-valid

- **80** `fi` → `fi` (meant if, missed)
    TJ WORD #474 typed="fi" prev="brittany" final="fi" outcome=kept by=space previews=2
    TJ WHY #474 AUTOCORRECT-SKIP word="fi" reason=already-valid

- **82** `boba` → `bona` (meant boba, broken)
    TJ WORD #486 typed="boba" prev="The" final="bona" outcome=autocorrected by=space branch=trie previews=5
    TJ WHY #486 TRIE-CANDIDATES word="boba" winner="bona" ranked=["bona"(cost=0.40 freq=38921 ctx=0), "bobs"(cost=0.40 freq=37106 ctx=0), "nova"(cost=0.80 freq=45231 ctx=0), "jobs"(cost=1.12 freq=52215 ctx=0), "bob"(cost=1.00 freq=48235 ctx=0)]
    TJ WHY #486 AUTOCORRECT branch=trie orig="boba" corr="bona" prev="The"

- **83** `airfryer` → `hairdryer` (meant airfryer, broken)
    TJ WORD #491 typed="airfryer" prev="The" final="hairdryer" outcome=autocorrected by=space branch=trie previews=13
    TJ WHY #491 TRIE-CANDIDATES word="airfryer" winner="hairdryer" ranked=["hairdryer"(cost=1.40 freq=38960 ctx=0)]
    TJ WHY #491 AUTOCORRECT branch=trie orig="airfryer" corr="hairdryer" prev="The"

- **83** `worls` → `world` (meant works, miscorrected)
    TJ WORD #492 typed="worls" prev="hairdryer" final="world" outcome=autocorrected by=space branch=trie previews=7
    TJ WHY #492 TRIE-CANDIDATES word="worls" winner="world" ranked=["world"(cost=0.40 freq=54603 ctx=0), "works"(cost=0.40 freq=50546 ctx=0), "words"(cost=1.00 freq=50323 ctx=0), "worms"(cost=0.72 freq=41764 ctx=0), "would"(cost=1.40 freq=55377 ctx=0)]
    TJ WHY #492 AUTOCORRECT branch=trie orig="worls" corr="world" prev="hairdryer"

- **84** `ia` → `ia` (meant is, missed)
    TJ WORD #496 typed="ia" prev="wifi" final="ia" outcome=kept by=space previews=2
    TJ WHY #496 AUTOCORRECT-SKIP word="ia" reason=already-valid

- **90** `idk` → `Idl` (meant idk, broken)
    TJ WORD #523 typed="Idk" prev=nil final="Idl" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #523 TRIE-CANDIDATES word="Idk" winner="idl" ranked=["idl"(cost=0.40 freq=38347 ctx=0), "id"(cost=1.00 freq=51085 ctx=0), "isk"(cost=0.40 freq=37199 ctx=0), "idm"(cost=0.45 freq=37440 ctx=0), "jdk"(cost=0.50 freq=38056 ctx=0)]
    TJ WHY #523 AUTOCORRECT branch=trie orig="Idk" corr="Idl" prev=nil

- **93** `brb` → `Ben` (meant brb, broken)
    TJ WORD #538 typed="Brb" prev=nil final="Ben" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #538 TRIE-CANDIDATES word="Brb" winner="ben" ranked=["ben"(cost=0.80 freq=46765 ctx=0), "grb"(cost=0.45 freq=36294 ctx=0), "bob"(cost=1.00 freq=48235 ctx=0), "feb"(cost=1.12 freq=50783 ctx=0), "br"(cost=1.00 freq=46161 ctx=0)]
    TJ WHY #538 AUTOCORRECT branch=trie orig="Brb" corr="Ben" prev=nil

- **94** `hry` → `Try` (meant Hey, miscorrected)
    TJ WORD #543 typed="Hry" prev=nil final="Try" outcome=autocorrected by=space branch=trie previews=4
    TJ WHY #543 TRIE-CANDIDATES word="Hry" winner="try" ranked=["hey"(cost=0.40 freq=47056 ctx=0), "try"(cost=0.64 freq=50954 ctx=0), "hrt"(cost=0.40 freq=37405 ctx=0), "gry"(cost=0.40 freq=37075 ctx=0), "hwy"(cost=0.80 freq=43303 ctx=0)]
    TJ WHY #543 AUTOCORRECT branch=trie orig="Hry" corr="Try" prev=nil

- **115** `texted` → `tested` (meant texted, broken)
    TJ WORD #676 typed="texted" prev="He" final="tested" outcome=autocorrected by=space branch=trie previews=7
    TJ WHY #676 TRIE-CANDIDATES word="texted" winner="tested" ranked=["tested"(cost=0.45 freq=46467 ctx=0), "tester"(cost=0.95 freq=41272 ctx=0), "rested"(cost=0.85 freq=38655 ctx=0), "tented"(cost=1.00 freq=37498 ctx=0), "texte"(cost=1.00 freq=36860 ctx=0)]
    TJ WHY #676 AUTOCORRECT branch=trie orig="texted" corr="tested" prev="He"

- **116** `coworker` → `coworkers` (meant coworker, broken)
    TJ WORD #682 typed="coworker" prev="My" final="coworkers" outcome=autocorrected by=space branch=trie previews=13
    TJ WHY #682 TRIE-CANDIDATES word="coworker" winner="coworkers" ranked=["coworkers"(cost=1.00 freq=36959 ctx=0), "worker"(cost=2.00 freq=45565 ctx=0), "cooker"(cost=2.00 freq=41844 ctx=0)]
    TJ WHY #682 AUTOCORRECT branch=trie orig="coworker" corr="coworkers" prev="My"

- **118** `its` → `It's` (meant Its, broken)
    TJ WORD #691 typed="Its" prev=nil final="It's" outcome=autocorrected by=space branch=contextual-contraction previews=3
    TJ WHY #691 AUTOCORRECT branch=contextual-contraction orig="Its" corr="It's" prev=nil

