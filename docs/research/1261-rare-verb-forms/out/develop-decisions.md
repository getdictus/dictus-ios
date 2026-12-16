# Decision log of develop on the #1261 runs

The typing journal (#1001) of the DEBUG replay (`run.sh --journal`) on develop `5815fd5e`, 2.1 defaults (`--spatial --bilingual --apple-dictionary --capital-i --elision-letter --french-everyday --contractions`). Corpus text only: no user text. Mirror and apply lines are left out.

## fr-1261, key centres

```
TJ WORD #1 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #1 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #2 typed="visualise" prev="Je" final="visualisée" outcome=autocorrected by=space branch=trie previews=16
TJ WHY #2 TRIE-CANDIDATES word="visualise" winner="visualisée" ranked=["visualisée"(cost=1.00 freq=4834 ctx=0), "visualisées"(cost=2.00 freq=3050 ctx=0)]
TJ WHY #2 AUTOCORRECT branch=trie orig="visualise" corr="visualisée" prev="Je"
TJ WORD #3 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #3 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #4 typed="visualises" prev="Tu" final="visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #4 TRIE-CANDIDATES word="visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WHY #4 AUTOCORRECT branch=trie orig="visualises" corr="visualisée" prev="Tu"
TJ WORD #5 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #5 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #6 typed="visualisez" prev="Vous" final="visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #6 TRIE-CANDIDATES word="visualisez" winner="visualisée" ranked=["visualisée"(cost=0.55 freq=4834 ctx=0), "visualisées"(cost=1.41 freq=3050 ctx=0)]
TJ WHY #6 AUTOCORRECT branch=trie orig="visualisez" corr="visualisée" prev="Vous"
TJ WORD #7 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #7 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #8 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #8 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #9 typed="visualiser" prev="faut" final="visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #9 TRIE-CANDIDATES word="visualiser" winner="visualisée" ranked=["visualisée"(cost=0.55 freq=4834 ctx=0), "visualisées"(cost=1.55 freq=3050 ctx=0)]
TJ WHY #9 AUTOCORRECT branch=trie orig="visualiser" corr="visualisée" prev="faut"
TJ WORD #10 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #10 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #11 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #11 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #12 typed="visualisee" prev="est" final="visualisée" outcome=autocorrected by=space branch=accent previews=18
TJ WHY #12 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #12 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="est", keeping "visualisée"
TJ WORD #13 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #13 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #14 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #14 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #15 typed="visualisees" prev="sont" final="visualisées" outcome=autocorrected by=space branch=accent previews=20
TJ WHY #15 AUTOCORRECT branch=accent orig="visualisees" corr="visualisées" prev="sont"
TJ WHY #15 NOTE bigram-rerank skipped (no evidence) for "visualisees" prev="sont", keeping "visualisées"
TJ WORD #16 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #16 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #17 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #17 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #18 typed="visualisé" prev="a" final="visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #18 TRIE-CANDIDATES word="visualisé" winner="visualisée" ranked=["visualisée"(cost=1.00 freq=4834 ctx=0), "ritualisé"(cost=1.85 freq=3050 ctx=0), "visualisées"(cost=2.00 freq=3050 ctx=0)]
TJ WHY #18 AUTOCORRECT branch=trie orig="visualisé" corr="visualisée" prev="a"
TJ WORD #19 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #19 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #20 typed="facture" prev="Je" final="facture" outcome=kept by=space previews=10
TJ WHY #20 AUTOCORRECT-SKIP word="facture" reason=already-valid
TJ WORD #21 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #21 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #22 typed="factures" prev="Tu" final="factures" outcome=kept by=space previews=11
TJ WHY #22 AUTOCORRECT-SKIP word="factures" reason=already-valid
TJ WORD #23 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #23 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #24 typed="facturez" prev="Vous" final="factures" outcome=autocorrected by=space branch=trie previews=12
TJ WHY #24 TRIE-CANDIDATES word="facturez" winner="factures" ranked=["factures"(cost=0.41 freq=29673 ctx=0), "facture"(cost=1.00 freq=30386 ctx=0), "facturée"(cost=0.55 freq=6100 ctx=0), "fractures"(cost=1.41 freq=22877 ctx=0), "factices"(cost=1.62 freq=17388 ctx=0)]
TJ WHY #24 AUTOCORRECT branch=trie orig="facturez" corr="factures" prev="Vous"
TJ WORD #25 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #25 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #26 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #26 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #27 typed="facturer" prev="faut" final="facturer" outcome=offered by=space previews=12
TJ WHY #27 TRIE-CANDIDATES word="facturer" kept ranked=["factures"(cost=0.81 freq=29673 ctx=0), "facture"(cost=1.00 freq=30386 ctx=0), "capturer"(cost=1.45 freq=27233 ctx=0), "facturée"(cost=0.55 freq=6100 ctx=0), "fractures"(cost=1.81 freq=22877 ctx=0)]
TJ WHY #27 AUTOCORRECT-SKIP word="facturer" reason=ambiguous-candidates
TJ WHY #27 TRIE-CANDIDATES word="facturer" kept ranked=["factored"(cost=1.30 freq=36177 ctx=0), "fractured"(cost=1.50 freq=37612 ctx=0), "lecturer"(cost=1.80 freq=42019 ctx=0), "captured"(cost=1.95 freq=43677 ctx=0), "fractures"(cost=1.81 freq=39613 ctx=0)]
TJ WHY #27 AUTOCORRECT-SKIP word="facturer" reason=ambiguous-candidates
TJ WORD #28 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #28 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #29 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #29 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #30 typed="facturee" prev="est" final="facturée" outcome=autocorrected by=space branch=accent previews=12
TJ WHY #30 AUTOCORRECT branch=accent orig="facturee" corr="facturée" prev="est"
TJ WHY #30 NOTE bigram-rerank skipped (no evidence) for "facturee" prev="est", keeping "facturée"
TJ WORD #31 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #31 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #32 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #32 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #33 typed="facturees" prev="sont" final="facturées" outcome=autocorrected by=space branch=accent previews=14
TJ WHY #33 AUTOCORRECT branch=accent orig="facturees" corr="facturées" prev="sont"
TJ WHY #33 NOTE bigram-rerank skipped (no evidence) for "facturees" prev="sont", keeping "facturées"
TJ WORD #34 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #34 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #35 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #35 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #36 typed="facturé" prev="a" final="facture" outcome=autocorrected by=space branch=trie previews=12
TJ WHY #36 TRIE-CANDIDATES word="facturé" winner="facture" ranked=["facture"(cost=0.15 freq=30386 ctx=0), "factures"(cost=1.15 freq=29673 ctx=0), "fracture"(cost=1.15 freq=26865 ctx=0), "fracturé"(cost=1.00 freq=18091 ctx=0), "capturé"(cost=1.45 freq=27401 ctx=0)]
TJ WHY #36 AUTOCORRECT branch=trie orig="facturé" corr="facture" prev="a"
TJ WORD #37 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #37 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #38 typed="temporise" prev="Je" final="emporis" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=15
TJ WHY #38 TRIE-CANDIDATES word="temporise" kept ranked=["temporaire"(cost=1.81 freq=27646 ctx=0), "temporisée"(cost=1.00 freq=4834 ctx=0), "emprise"(cost=2.00 freq=25426 ctx=0), "terrorise"(cost=2.00 freq=20481 ctx=0)]
TJ WHY #38 AUTOCORRECT-SKIP word="temporise" reason=ambiguous-candidates
TJ WHY #38 TRIE-CANDIDATES word="temporise" winner="emporis" ranked=["emporis"(cost=2.00 freq=36147 ctx=0)]
TJ WHY #38 AUTOCORRECT branch=trie orig="temporise" corr="emporis" prev="Je"
TJ WHY #38 AUTOCORRECT branch=bilingual.otherFixes.fr orig="temporise" corr="emporis" prev="Je"
TJ WORD #39 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #39 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #40 typed="temporises" prev="Tu" final="temporisée" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #40 TRIE-CANDIDATES word="temporises" winner="temporisée" ranked=["temporisée"(cost=0.65 freq=4834 ctx=0), "temporaires"(cost=1.81 freq=19899 ctx=0), "réapprises"(cost=1.95 freq=4834 ctx=0)]
TJ WHY #40 AUTOCORRECT branch=trie orig="temporises" corr="temporisée" prev="Tu"
TJ WORD #41 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #41 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #42 typed="temporisez" prev="Vous" final="temporisée" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #42 TRIE-CANDIDATES word="temporisez" winner="temporisée" ranked=["temporisée"(cost=0.55 freq=4834 ctx=0)]
TJ WHY #42 AUTOCORRECT branch=trie orig="temporisez" corr="temporisée" prev="Vous"
TJ WORD #43 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #43 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #44 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #44 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #45 typed="temporiser" prev="faut" final="temporisée" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #45 TRIE-CANDIDATES word="temporiser" winner="temporisée" ranked=["temporisée"(cost=0.55 freq=4834 ctx=0), "terroriser"(cost=2.00 freq=21619 ctx=0)]
TJ WHY #45 AUTOCORRECT branch=trie orig="temporiser" corr="temporisée" prev="faut"
TJ WORD #46 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #46 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #47 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #47 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #48 typed="temporisee" prev="est" final="temporisée" outcome=autocorrected by=space branch=accent previews=17
TJ WHY #48 AUTOCORRECT branch=accent orig="temporisee" corr="temporisée" prev="est"
TJ WHY #48 NOTE bigram-rerank skipped (no evidence) for "temporisee" prev="est", keeping "temporisée"
TJ WORD #49 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #49 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #50 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #50 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #51 typed="temporisees" prev="sont" final="temporisée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #51 TRIE-CANDIDATES word="temporisees" winner="temporisée" ranked=["temporisée"(cost=1.15 freq=4834 ctx=0)]
TJ WHY #51 AUTOCORRECT branch=trie orig="temporisees" corr="temporisée" prev="sont"
TJ WORD #52 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #52 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #53 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #53 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #54 typed="temporisé" prev="a" final="emporis" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=17
TJ WHY #54 TRIE-CANDIDATES word="temporisé" kept ranked=["temporaire"(cost=1.96 freq=27646 ctx=0), "temporisée"(cost=1.00 freq=4834 ctx=0), "terrorisé"(cost=2.00 freq=20222 ctx=0)]
TJ WHY #54 AUTOCORRECT-SKIP word="temporisé" reason=ambiguous-candidates
TJ WHY #54 TRIE-CANDIDATES word="temporisé" winner="emporis" ranked=["emporis"(cost=2.00 freq=36147 ctx=0)]
TJ WHY #54 AUTOCORRECT branch=trie orig="temporisé" corr="emporis" prev="a"
TJ WHY #54 AUTOCORRECT branch=bilingual.otherFixes.fr orig="temporisé" corr="emporis" prev="a"
TJ WORD #55 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #55 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #56 typed="colorie" prev="Je" final="colorié" outcome=autocorrected by=space branch=accent previews=11
TJ WHY #56 AUTOCORRECT branch=accent orig="colorie" corr="colorié" prev="Je"
TJ WHY #56 NOTE bigram-rerank skipped (no evidence) for "colorie" prev="Je", keeping "colorié"
TJ WORD #57 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #57 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #58 typed="colories" prev="Tu" final="coloriés" outcome=autocorrected by=space branch=accent previews=13
TJ WHY #58 AUTOCORRECT branch=accent orig="colories" corr="coloriés" prev="Tu"
TJ WHY #58 NOTE bigram-rerank skipped (no evidence) for "colories" prev="Tu", keeping "coloriés"
TJ WORD #59 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #59 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #60 typed="coloriez" prev="Vous" final="coloriez" outcome=offered by=space previews=13
TJ WHY #60 TRIE-CANDIDATES word="coloriez" kept ranked=["coloriés"(cost=0.56 freq=16943 ctx=0), "coloriée"(cost=0.55 freq=15387 ctx=0), "colonies"(cost=1.41 freq=27242 ctx=0), "comptiez"(cost=1.20 freq=20396 ctx=0), "colorié"(cost=1.15 freq=16849 ctx=0)]
TJ WHY #60 AUTOCORRECT-SKIP word="coloriez" reason=ambiguous-candidates
TJ WHY #60 TRIE-CANDIDATES word="coloriez" kept ranked=["calories"(cost=1.41 freq=42224 ctx=0), "colonies"(cost=1.41 freq=40800 ctx=0), "colored"(cost=1.64 freq=44313 ctx=0), "comprise"(cost=1.70 freq=40912 ctx=0), "chloride"(cost=1.81 freq=41412 ctx=0)]
TJ WHY #60 AUTOCORRECT-SKIP word="coloriez" reason=ambiguous-candidates
TJ WORD #61 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #61 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #62 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #62 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #63 typed="colorier" prev="faut" final="coloriée" outcome=autocorrected by=space branch=trie previews=13
TJ WHY #63 TRIE-CANDIDATES word="colorier" winner="coloriée" ranked=["coloriée"(cost=0.55 freq=15387 ctx=0), "collier"(cost=1.41 freq=32708 ctx=0), "coloriés"(cost=0.96 freq=16943 ctx=0), "colorié"(cost=1.15 freq=16849 ctx=0), "comprise"(cost=1.70 freq=25385 ctx=0)]
TJ WHY #63 AUTOCORRECT branch=trie orig="colorier" corr="coloriée" prev="faut"
TJ WORD #64 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #64 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #65 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #65 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #66 typed="coloriee" prev="est" final="coloriée" outcome=autocorrected by=space branch=accent previews=13
TJ WHY #66 AUTOCORRECT branch=accent orig="coloriee" corr="coloriée" prev="est"
TJ WHY #66 NOTE bigram-rerank skipped (no evidence) for "coloriee" prev="est", keeping "coloriée"
TJ WORD #67 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #67 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #68 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #68 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #69 typed="coloriees" prev="sont" final="coloriées" outcome=autocorrected by=space branch=accent previews=15
TJ WHY #69 AUTOCORRECT branch=accent orig="coloriees" corr="coloriées" prev="sont"
TJ WHY #69 NOTE bigram-rerank skipped (no evidence) for "coloriees" prev="sont", keeping "coloriées"
TJ WORD #70 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #70 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #71 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #71 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #72 typed="colorié" prev="a" final="colorié" outcome=kept by=space previews=12
TJ WHY #72 AUTOCORRECT-SKIP word="colorié" reason=already-valid
TJ WORD #73 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #73 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #74 typed="intensifie" prev="Je" final="intensified" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=17
TJ WHY #74 TRIE-CANDIDATES word="intensifie" kept ranked=["intensité"(cost=1.65 freq=28253 ctx=0), "intensifs"(cost=1.50 freq=21318 ctx=0), "intensive"(cost=1.45 freq=19000 ctx=0), "intensifiée"(cost=1.00 freq=4834 ctx=0), "intensif"(cost=2.00 freq=19602 ctx=0)]
TJ WHY #74 AUTOCORRECT-SKIP word="intensifie" reason=ambiguous-candidates
TJ WHY #74 SPLIT word="intensifie" boundary="inte dixie" bigram=nil → "inte dixie"
TJ WHY #74 NOTE split "inte dixie" rejected (ED comparison favored single-word)
TJ WHY #74 TRIE-CANDIDATES word="intensifie" winner="intensified" ranked=["intensified"(cost=1.00 freq=37680 ctx=0), "intensive"(cost=1.45 freq=44240 ctx=0), "intensities"(cost=1.50 freq=37469 ctx=0), "intensify"(cost=1.80 freq=37049 ctx=0)]
TJ WHY #74 AUTOCORRECT branch=trie orig="intensifie" corr="intensified" prev="Je"
TJ WHY #74 AUTOCORRECT branch=bilingual.otherFixes.fr orig="intensifie" corr="intensified" prev="Je"
TJ WORD #75 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #75 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #76 typed="intensifies" prev="Tu" final="intensifiée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #76 TRIE-CANDIDATES word="intensifies" winner="intensifiée" ranked=["intensifiée"(cost=0.65 freq=4834 ctx=0), "intensifiées"(cost=1.00 freq=9151 ctx=0), "intensifs"(cost=2.00 freq=21318 ctx=0), "intensités"(cost=1.65 freq=4834 ctx=0)]
TJ WHY #76 AUTOCORRECT branch=trie orig="intensifies" corr="intensifiée" prev="Tu"
TJ WORD #77 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #77 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #78 typed="intensifiez" prev="Vous" final="intensifiée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #78 TRIE-CANDIDATES word="intensifiez" winner="intensifiée" ranked=["intensifiée"(cost=0.55 freq=4834 ctx=0), "intensifiées"(cost=1.41 freq=9151 ctx=0)]
TJ WHY #78 AUTOCORRECT branch=trie orig="intensifiez" corr="intensifiée" prev="Vous"
TJ WORD #79 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #79 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #80 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #80 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #81 typed="intensifier" prev="faut" final="intensifiée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #81 TRIE-CANDIDATES word="intensifier" winner="intensifiée" ranked=["intensifiée"(cost=0.55 freq=4834 ctx=0), "intensifiées"(cost=1.55 freq=9151 ctx=0)]
TJ WHY #81 AUTOCORRECT branch=trie orig="intensifier" corr="intensifiée" prev="faut"
TJ WORD #82 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #82 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #83 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #83 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #84 typed="intensifiee" prev="est" final="intensifiée" outcome=autocorrected by=space branch=accent previews=19
TJ WHY #84 AUTOCORRECT branch=accent orig="intensifiee" corr="intensifiée" prev="est"
TJ WHY #84 NOTE bigram-rerank skipped (no evidence) for "intensifiee" prev="est", keeping "intensifiée"
TJ WORD #85 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #85 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #86 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #86 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #87 typed="intensifiees" prev="sont" final="intensifiées" outcome=autocorrected by=space branch=accent previews=21
TJ WHY #87 AUTOCORRECT branch=accent orig="intensifiees" corr="intensifiées" prev="sont"
TJ WHY #87 NOTE bigram-rerank skipped (no evidence) for "intensifiees" prev="sont", keeping "intensifiées"
TJ WORD #88 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #88 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #89 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #89 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #90 typed="intensifié" prev="a" final="intensified" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=19
TJ WHY #90 TRIE-CANDIDATES word="intensifié" kept ranked=["intensité"(cost=1.50 freq=28253 ctx=0), "intensive"(cost=1.60 freq=19000 ctx=0), "intensifiée"(cost=1.00 freq=4834 ctx=0), "intensifs"(cost=2.00 freq=21318 ctx=0), "intensif"(cost=2.00 freq=19602 ctx=0)]
TJ WHY #90 AUTOCORRECT-SKIP word="intensifié" reason=ambiguous-candidates
TJ WHY #90 SPLIT word="intensifié" boundary="inte dixie" bigram=nil → "inte dixie"
TJ WHY #90 NOTE split "inte dixie" rejected (ED comparison favored single-word)
TJ WHY #90 TRIE-CANDIDATES word="intensifié" winner="intensified" ranked=["intensified"(cost=1.15 freq=37680 ctx=0), "intensive"(cost=1.60 freq=44240 ctx=0), "intensities"(cost=1.65 freq=37469 ctx=0), "intensify"(cost=1.80 freq=37049 ctx=0)]
TJ WHY #90 AUTOCORRECT branch=trie orig="intensifié" corr="intensified" prev="a"
TJ WHY #90 AUTOCORRECT branch=bilingual.otherFixes.fr orig="intensifié" corr="intensified" prev="a"
TJ WORD #91 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #91 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #92 typed="accapare" prev="Je" final="accapare" outcome=kept by=space previews=14
TJ WHY #92 AUTOCORRECT-SKIP word="accapare" reason=already-valid
TJ WORD #93 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #93 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #94 typed="accapares" prev="Tu" final="accaparés" outcome=autocorrected by=space branch=accent previews=16
TJ WHY #94 AUTOCORRECT branch=accent orig="accapares" corr="accaparés" prev="Tu"
TJ WHY #94 NOTE bigram-rerank skipped (no evidence) for "accapares" prev="Tu", keeping "accaparés"
TJ WORD #95 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #95 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #96 typed="accaparez" prev="Vous" final="accaparez" outcome=offered by=space previews=16
TJ WHY #96 TRIE-CANDIDATES word="accaparez" kept ranked=["accaparée"(cost=0.55 freq=11917 ctx=0), "accaparés"(cost=0.56 freq=8563 ctx=0), "accapare"(cost=1.00 freq=16552 ctx=0), "accaparé"(cost=1.15 freq=16448 ctx=0), "accaparées"(cost=1.41 freq=4834 ctx=0)]
TJ WHY #96 AUTOCORRECT-SKIP word="accaparez" reason=ambiguous-candidates
TJ WHY #96 TRIE-CANDIDATES word="accaparez" kept ranked=[]
TJ WHY #96 AUTOCORRECT-SKIP word="accaparez" reason=no-trie-candidate
TJ WORD #97 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #97 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #98 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #98 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #99 typed="accaparer" prev="faut" final="accaparée" outcome=autocorrected by=space branch=trie previews=16
TJ WHY #99 TRIE-CANDIDATES word="accaparer" winner="accaparée" ranked=["accaparée"(cost=0.55 freq=11917 ctx=0), "accapare"(cost=1.00 freq=16552 ctx=0), "accaparé"(cost=1.15 freq=16448 ctx=0), "accaparés"(cost=0.96 freq=8563 ctx=0), "accaparées"(cost=1.55 freq=4834 ctx=0)]
TJ WHY #99 AUTOCORRECT branch=trie orig="accaparer" corr="accaparée" prev="faut"
TJ WORD #100 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #100 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #101 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #101 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #102 typed="accaparee" prev="est" final="accaparée" outcome=autocorrected by=space branch=accent previews=17
TJ WHY #102 AUTOCORRECT branch=accent orig="accaparee" corr="accaparée" prev="est"
TJ WHY #102 NOTE bigram-rerank skipped (no evidence) for "accaparee" prev="est", keeping "accaparée"
TJ WORD #103 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #103 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #104 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #104 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #105 typed="accaparees" prev="sont" final="accaparées" outcome=autocorrected by=space branch=accent previews=19
TJ WHY #105 AUTOCORRECT branch=accent orig="accaparees" corr="accaparées" prev="sont"
TJ WHY #105 NOTE bigram-rerank skipped (no evidence) for "accaparees" prev="sont", keeping "accaparées"
TJ WORD #106 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #106 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #107 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #107 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #108 typed="accaparé" prev="a" final="accaparé" outcome=kept by=space previews=16
TJ WHY #108 AUTOCORRECT-SKIP word="accaparé" reason=already-valid
TJ WORD #109 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #109 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #110 typed="verbalise" prev="Je" final="herbalife" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=21
TJ WHY #110 SPLIT word="verbalise" boundary="ver amuse" bigram=nil → "ver amuse"
TJ WHY #110 NOTE split "ver amuse" rejected (ED comparison favored single-word)
TJ WHY #110 TRIE-CANDIDATES word="verbalise" kept ranked=["verbales"(cost=1.70 freq=19339 ctx=0), "verbalisée"(cost=1.00 freq=3050 ctx=0), "verbale"(cost=2.00 freq=21318 ctx=0)]
TJ WHY #110 AUTOCORRECT-SKIP word="verbalise" reason=ambiguous-candidates
TJ WHY #110 SPLIT word="verbalise" boundary="ver alice" bigram=nil → "ver alice"
TJ WHY #110 NOTE split "ver alice" rejected (ED comparison favored single-word)
TJ WHY #110 TRIE-CANDIDATES word="verbalise" winner="herbalife" ranked=["herbalife"(cost=1.52 freq=37745 ctx=0)]
TJ WHY #110 AUTOCORRECT branch=trie orig="verbalise" corr="herbalife" prev="Je"
TJ WHY #110 AUTOCORRECT branch=bilingual.otherFixes.fr orig="verbalise" corr="herbalife" prev="Je"
TJ WORD #111 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #111 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #112 typed="verbalises" prev="Tu" final="ver valises" outcome=autocorrected by=space branch=split-boundary previews=24
TJ WHY #112 SPLIT word="verbalises" boundary="ver valises" bigram=nil → "ver valises"
TJ WHY #112 AUTOCORRECT branch=split-boundary orig="verbalises" corr="ver valises" prev="Tu"
TJ WHY #112 NOTE bigram-rerank skipped (no evidence) for "verbalises" prev="Tu", keeping "ver valises"
TJ WORD #113 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #113 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #114 typed="verbalisez" prev="Vous" final="verbalisée" outcome=autocorrected by=space branch=trie previews=25
TJ WHY #114 SPLIT word="verbalisez" boundary="ver amusez" bigram=nil → "ver amusez"
TJ WHY #114 NOTE split "ver amusez" rejected (ED comparison favored single-word)
TJ WHY #114 TRIE-CANDIDATES word="verbalisez" winner="verbalisée" ranked=["verbalisée"(cost=0.55 freq=3050 ctx=0)]
TJ WHY #114 AUTOCORRECT branch=trie orig="verbalisez" corr="verbalisée" prev="Vous"
TJ WORD #115 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #115 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #116 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #116 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #117 typed="verbaliser" prev="faut" final="verbalisée" outcome=autocorrected by=space branch=trie previews=25
TJ WHY #117 SPLIT word="verbaliser" boundary="ver amuser" bigram=nil → "ver amuser"
TJ WHY #117 NOTE split "ver amuser" rejected (ED comparison favored single-word)
TJ WHY #117 TRIE-CANDIDATES word="verbaliser" winner="verbalisée" ranked=["verbalisée"(cost=0.55 freq=3050 ctx=0)]
TJ WHY #117 AUTOCORRECT branch=trie orig="verbaliser" corr="verbalisée" prev="faut"
TJ WORD #118 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #118 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #119 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #119 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #120 typed="verbalisee" prev="est" final="verbalisée" outcome=autocorrected by=space branch=accent previews=23
TJ WHY #120 AUTOCORRECT branch=accent orig="verbalisee" corr="verbalisée" prev="est"
TJ WHY #120 NOTE bigram-rerank skipped (no evidence) for "verbalisee" prev="est", keeping "verbalisée"
TJ WORD #121 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #121 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #122 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #122 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #123 typed="verbalisees" prev="sont" final="verbalisée" outcome=autocorrected by=space branch=trie previews=27
TJ WHY #123 SPLIT word="verbalisees" boundary="ver laisses" bigram=nil → "ver laisses"
TJ WHY #123 NOTE split "ver laisses" rejected (ED comparison favored single-word)
TJ WHY #123 TRIE-CANDIDATES word="verbalisees" winner="verbalisée" ranked=["verbalisée"(cost=1.15 freq=3050 ctx=0)]
TJ WHY #123 AUTOCORRECT branch=trie orig="verbalisees" corr="verbalisée" prev="sont"
TJ WORD #124 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #124 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #125 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #125 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #126 typed="verbalisé" prev="a" final="verbalisée" outcome=autocorrected by=space branch=trie previews=25
TJ WHY #126 SPLIT word="verbalisé" boundary="ver amuse" bigram=nil → "ver amuse"
TJ WHY #126 NOTE split "ver amuse" rejected (ED comparison favored single-word)
TJ WHY #126 TRIE-CANDIDATES word="verbalisé" winner="verbalisée" ranked=["verbalisée"(cost=1.00 freq=3050 ctx=0), "verbales"(cost=2.00 freq=19339 ctx=0)]
TJ WHY #126 AUTOCORRECT branch=trie orig="verbalisé" corr="verbalisée" prev="a"
TJ WORD #127 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #127 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #128 typed="sanctionne" prev="Je" final="sanctionnée" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #128 TRIE-CANDIDATES word="sanctionne" winner="sanctionnée" ranked=["sanctionnée"(cost=1.00 freq=15112 ctx=0), "fonctionne"(cost=1.80 freq=33097 ctx=0), "sanctions"(cost=1.50 freq=22223 ctx=0), "sanctionnés"(cost=1.15 freq=9669 ctx=0), "fonctionné"(cost=1.95 freq=23988 ctx=0)]
TJ WHY #128 AUTOCORRECT branch=trie orig="sanctionne" corr="sanctionnée" prev="Je"
TJ WORD #129 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #129 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #130 typed="sanctionnes" prev="Tu" final="sanctionnés" outcome=autocorrected by=space branch=accent previews=19
TJ WHY #130 AUTOCORRECT branch=accent orig="sanctionnes" corr="sanctionnés" prev="Tu"
TJ WHY #130 NOTE bigram-rerank skipped (no evidence) for "sanctionnes" prev="Tu", keeping "sanctionnés"
TJ WORD #131 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #131 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #132 typed="sanctionnez" prev="Vous" final="sanctionnée" outcome=autocorrected by=space branch=spatial previews=19
TJ WHY #132 TRIE-CANDIDATES word="sanctionnez" kept ranked=["sanctionnée"(cost=0.55 freq=15112 ctx=0), "sanctionnés"(cost=0.56 freq=9669 ctx=0), "sanctionnées"(cost=1.41 freq=12468 ctx=0)]
TJ WHY #132 AUTOCORRECT-SKIP word="sanctionnez" reason=ambiguous-candidates
TJ WHY #132 AUTOCORRECT branch=spatial orig="sanctionnez" corr="sanctionnée" prev="Vous"
TJ WORD #133 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #133 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #134 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #134 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #135 typed="sanctionner" prev="faut" final="sanctionnée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #135 TRIE-CANDIDATES word="sanctionner" winner="sanctionnée" ranked=["sanctionnée"(cost=0.55 freq=15112 ctx=0), "sanctionnés"(cost=0.96 freq=9669 ctx=0), "fonctionner"(cost=1.80 freq=28656 ctx=0), "sanctionnées"(cost=1.55 freq=12468 ctx=0), "actionner"(cost=2.00 freq=18503 ctx=0)]
TJ WHY #135 AUTOCORRECT branch=trie orig="sanctionner" corr="sanctionnée" prev="faut"
TJ WORD #136 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #136 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #137 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #137 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #138 typed="sanctionnee" prev="est" final="sanctionnée" outcome=autocorrected by=space branch=accent previews=19
TJ WHY #138 AUTOCORRECT branch=accent orig="sanctionnee" corr="sanctionnée" prev="est"
TJ WHY #138 NOTE bigram-rerank skipped (no evidence) for "sanctionnee" prev="est", keeping "sanctionnée"
TJ WORD #139 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #139 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #140 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #140 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #141 typed="sanctionnees" prev="sont" final="sanctionnées" outcome=autocorrected by=space branch=accent previews=21
TJ WHY #141 AUTOCORRECT branch=accent orig="sanctionnees" corr="sanctionnées" prev="sont"
TJ WHY #141 NOTE bigram-rerank skipped (no evidence) for "sanctionnees" prev="sont", keeping "sanctionnées"
TJ WORD #142 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #142 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #143 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #143 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #144 typed="sanctionné" prev="a" final="sanctionnée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #144 TRIE-CANDIDATES word="sanctionné" winner="sanctionnée" ranked=["sanctionnée"(cost=1.00 freq=15112 ctx=0), "fonctionne"(cost=1.95 freq=33097 ctx=0), "sanctionnés"(cost=1.00 freq=9669 ctx=0), "fonctionné"(cost=1.80 freq=23988 ctx=0), "sanction"(cost=2.00 freq=22223 ctx=0)]
TJ WHY #144 AUTOCORRECT branch=trie orig="sanctionné" corr="sanctionnée" prev="a"
TJ WORD #145 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #145 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #146 typed="raccorde" prev="Je" final="accords" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=13
TJ WHY #146 TRIE-CANDIDATES word="raccorde" kept ranked=["accorde"(cost=1.00 freq=32316 ctx=0), "accordé"(cost=1.15 freq=28854 ctx=0), "raccord"(cost=1.00 freq=19172 ctx=0), "accords"(cost=1.50 freq=28537 ctx=0), "raccordés"(cost=1.15 freq=9669 ctx=0)]
TJ WHY #146 AUTOCORRECT-SKIP word="raccorde" reason=ambiguous-candidates
TJ WHY #146 TRIE-CANDIDATES word="raccorde" winner="accords" ranked=["accords"(cost=1.50 freq=37120 ctx=0), "accord"(cost=2.00 freq=42377 ctx=0), "radford"(cost=1.89 freq=37698 ctx=0), "accorded"(cost=2.00 freq=37545 ctx=0)]
TJ WHY #146 AUTOCORRECT branch=trie orig="raccorde" corr="accords" prev="Je"
TJ WHY #146 AUTOCORRECT branch=bilingual.otherFixes.fr orig="raccorde" corr="accords" prev="Je"
TJ WORD #147 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #147 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #148 typed="raccordes" prev="Tu" final="raccordés" outcome=autocorrected by=space branch=accent previews=15
TJ WHY #148 AUTOCORRECT branch=accent orig="raccordes" corr="raccordés" prev="Tu"
TJ WHY #148 NOTE bigram-rerank skipped (no evidence) for "raccordes" prev="Tu", keeping "raccordés"
TJ WORD #149 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #149 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #150 typed="raccordez" prev="Vous" final="accordez" outcome=autocorrected by=space branch=trie previews=15
TJ WHY #150 TRIE-CANDIDATES word="raccordez" winner="accordez" ranked=["accordez"(cost=1.00 freq=26836 ctx=0), "raccordés"(cost=0.56 freq=9669 ctx=0), "raccordée"(cost=0.55 freq=4834 ctx=0), "accorder"(cost=1.80 freq=31142 ctx=0), "accordée"(cost=1.55 freq=25173 ctx=0)]
TJ WHY #150 AUTOCORRECT branch=trie orig="raccordez" corr="accordez" prev="Vous"
TJ WORD #151 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #151 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #152 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #152 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #153 typed="raccorder" prev="faut" final="accorder" outcome=autocorrected by=space branch=trie previews=15
TJ WHY #153 TRIE-CANDIDATES word="raccorder" winner="accorder" ranked=["accorder"(cost=1.00 freq=31142 ctx=0), "raccordée"(cost=0.55 freq=4834 ctx=0), "accordée"(cost=1.55 freq=25173 ctx=0), "raccordés"(cost=0.96 freq=9669 ctx=0), "accordez"(cost=1.80 freq=26836 ctx=0)]
TJ WHY #153 AUTOCORRECT branch=trie orig="raccorder" corr="accorder" prev="faut"
TJ WORD #154 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #154 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #155 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #155 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #156 typed="raccordee" prev="est" final="raccordée" outcome=autocorrected by=space branch=accent previews=15
TJ WHY #156 AUTOCORRECT branch=accent orig="raccordee" corr="raccordée" prev="est"
TJ WHY #156 NOTE bigram-rerank skipped (no evidence) for "raccordee" prev="est", keeping "raccordée"
TJ WORD #157 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #157 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #158 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #158 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #159 typed="raccordees" prev="sont" final="raccordées" outcome=autocorrected by=space branch=accent previews=17
TJ WHY #159 AUTOCORRECT branch=accent orig="raccordees" corr="raccordées" prev="sont"
TJ WHY #159 NOTE bigram-rerank skipped (no evidence) for "raccordees" prev="sont", keeping "raccordées"
TJ WORD #160 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #160 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #161 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #161 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #162 typed="raccordé" prev="a" final="raccordé" outcome=offered by=space previews=15
TJ WHY #162 TRIE-CANDIDATES word="raccordé" kept ranked=["accorde"(cost=1.15 freq=32316 ctx=0), "accordé"(cost=1.00 freq=28854 ctx=0), "raccord"(cost=1.00 freq=19172 ctx=0), "raccordés"(cost=1.00 freq=9669 ctx=0), "accords"(cost=2.00 freq=28537 ctx=0)]
TJ WHY #162 AUTOCORRECT-SKIP word="raccordé" reason=ambiguous-candidates
TJ WHY #162 TRIE-CANDIDATES word="raccordé" kept ranked=["accord"(cost=2.00 freq=42377 ctx=0), "radford"(cost=1.89 freq=37698 ctx=0), "accords"(cost=2.00 freq=37120 ctx=0)]
TJ WHY #162 AUTOCORRECT-SKIP word="raccordé" reason=ambiguous-candidates
TJ WORD #163 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #163 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #164 typed="squatte" prev="Je" final="squatte" outcome=offered by=space branch=trie previews=12
TJ WHY #164 TRIE-CANDIDATES word="squatte" kept ranked=["quatre"(cost=1.40 freq=43367 ctx=0), "square"(cost=1.40 freq=29515 ctx=0), "quarts"(cost=1.90 freq=29243 ctx=0), "squattée"(cost=1.00 freq=4834 ctx=0), "squares"(cost=1.70 freq=20086 ctx=0)]
TJ WHY #164 AUTOCORRECT-SKIP word="squatte" reason=ambiguous-candidates
TJ WHY #164 TRIE-CANDIDATES word="squatte" winner="square" ranked=["square"(cost=1.40 freq=48379 ctx=0), "squares"(cost=1.70 freq=42032 ctx=0), "squared"(cost=1.61 freq=39893 ctx=0), "equate"(cost=1.50 freq=36953 ctx=0), "quartz"(cost=1.80 freq=42333 ctx=0)]
TJ WHY #164 AUTOCORRECT branch=trie orig="squatte" corr="square" prev="Je"
TJ WORD #165 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #165 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #166 typed="squattes" prev="Tu" final="squattés" outcome=autocorrected by=space branch=accent previews=14
TJ WHY #166 AUTOCORRECT branch=accent orig="squattes" corr="squattés" prev="Tu"
TJ WHY #166 NOTE bigram-rerank skipped (no evidence) for "squattes" prev="Tu", keeping "squattés"
TJ WORD #167 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #167 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #168 typed="squattez" prev="Vous" final="squares" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=14
TJ WHY #168 TRIE-CANDIDATES word="squattez" kept ranked=["squattée"(cost=0.55 freq=4834 ctx=0), "squattés"(cost=0.56 freq=4834 ctx=0), "quittez"(cost=2.00 freq=32004 ctx=0), "squares"(cost=1.81 freq=20086 ctx=0), "squattées"(cost=1.41 freq=4834 ctx=0)]
TJ WHY #168 AUTOCORRECT-SKIP word="squattez" reason=ambiguous-candidates
TJ WHY #168 TRIE-CANDIDATES word="squattez" winner="squares" ranked=["squares"(cost=1.81 freq=42032 ctx=0), "equates"(cost=1.91 freq=36101 ctx=0)]
TJ WHY #168 AUTOCORRECT branch=trie orig="squattez" corr="squares" prev="Vous"
TJ WHY #168 AUTOCORRECT branch=bilingual.otherFixes.fr orig="squattez" corr="squares" prev="Vous"
TJ WORD #169 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #169 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #170 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #170 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #171 typed="squatter" prev="faut" final="quarter" outcome=autocorrected by=space branch=trie,bilingual.otherFixes.fr previews=14
TJ WHY #171 TRIE-CANDIDATES word="squatter" kept ranked=["quitter"(cost=2.00 freq=39940 ctx=0), "squattée"(cost=0.55 freq=4834 ctx=0), "squattés"(cost=0.96 freq=4834 ctx=0), "squattées"(cost=1.55 freq=4834 ctx=0)]
TJ WHY #171 AUTOCORRECT-SKIP word="squatter" reason=ambiguous-candidates
TJ WHY #171 TRIE-CANDIDATES word="squatter" winner="quarter" ranked=["quarter"(cost=1.40 freq=47789 ctx=0), "shatter"(cost=1.50 freq=36233 ctx=0), "quartet"(cost=1.80 freq=41868 ctx=0), "squared"(cost=1.90 freq=39893 ctx=0), "shutter"(cost=2.00 freq=41211 ctx=0)]
TJ WHY #171 AUTOCORRECT branch=trie orig="squatter" corr="quarter" prev="faut"
TJ WHY #171 AUTOCORRECT branch=bilingual.otherFixes.fr orig="squatter" corr="quarter" prev="faut"
TJ WORD #172 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #172 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #173 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #173 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #174 typed="squattee" prev="est" final="squattée" outcome=autocorrected by=space branch=accent previews=14
TJ WHY #174 AUTOCORRECT branch=accent orig="squattee" corr="squattée" prev="est"
TJ WHY #174 NOTE bigram-rerank skipped (no evidence) for "squattee" prev="est", keeping "squattée"
TJ WORD #175 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #175 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #176 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #176 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #177 typed="squattees" prev="sont" final="squattées" outcome=autocorrected by=space branch=accent previews=16
TJ WHY #177 AUTOCORRECT branch=accent orig="squattees" corr="squattées" prev="sont"
TJ WHY #177 NOTE bigram-rerank skipped (no evidence) for "squattees" prev="sont", keeping "squattées"
TJ WORD #178 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #178 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #179 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #179 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #180 typed="squatté" prev="a" final="squatté" outcome=offered by=space branch=trie previews=14
TJ WHY #180 TRIE-CANDIDATES word="squatté" kept ranked=["quatre"(cost=1.55 freq=43367 ctx=0), "square"(cost=1.55 freq=29515 ctx=0), "quitté"(cost=2.00 freq=38435 ctx=0), "squattée"(cost=1.00 freq=4834 ctx=0), "squattés"(cost=1.00 freq=4834 ctx=0)]
TJ WHY #180 AUTOCORRECT-SKIP word="squatté" reason=ambiguous-candidates
TJ WHY #180 TRIE-CANDIDATES word="squatté" winner="square" ranked=["square"(cost=1.55 freq=48379 ctx=0), "equate"(cost=1.65 freq=36953 ctx=0), "squat"(cost=2.00 freq=37725 ctx=0), "duarte"(cost=1.95 freq=36413 ctx=0)]
TJ WHY #180 AUTOCORRECT branch=trie orig="squatté" corr="square" prev="a"
TJ WORD #181 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #181 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #182 typed="authentifie" prev="Je" final="authentifie" outcome=offered by=space previews=20
TJ WHY #182 TRIE-CANDIDATES word="authentifie" kept ranked=["authentique"(cost=1.40 freq=29220 ctx=0), "authentifiée"(cost=1.00 freq=10133 ctx=0), "authenticité"(cost=1.60 freq=21961 ctx=0), "authentifiés"(cost=1.15 freq=4834 ctx=0), "authentifiées"(cost=2.00 freq=4834 ctx=0)]
TJ WHY #182 AUTOCORRECT-SKIP word="authentifie" reason=ambiguous-candidates
TJ WHY #182 TRIE-CANDIDATES word="authentifie" kept ranked=[]
TJ WHY #182 AUTOCORRECT-SKIP word="authentifie" reason=no-trie-candidate
TJ WORD #183 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #183 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #184 typed="authentifies" prev="Tu" final="authentifiés" outcome=autocorrected by=space branch=accent previews=22
TJ WHY #184 AUTOCORRECT branch=accent orig="authentifies" corr="authentifiés" prev="Tu"
TJ WHY #184 NOTE bigram-rerank skipped (no evidence) for "authentifies" prev="Tu", keeping "authentifiés"
TJ WORD #185 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #185 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #186 typed="authentifiez" prev="Vous" final="authentifiez" outcome=offered by=space previews=22
TJ WHY #186 TRIE-CANDIDATES word="authentifiez" kept ranked=["authentifiée"(cost=0.55 freq=10133 ctx=0), "authentifiés"(cost=0.56 freq=4834 ctx=0), "authentiques"(cost=1.81 freq=23776 ctx=0), "authentifiées"(cost=1.41 freq=4834 ctx=0)]
TJ WHY #186 AUTOCORRECT-SKIP word="authentifiez" reason=ambiguous-candidates
TJ WHY #186 TRIE-CANDIDATES word="authentifiez" kept ranked=[]
TJ WHY #186 AUTOCORRECT-SKIP word="authentifiez" reason=no-trie-candidate
TJ WORD #187 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #187 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #188 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #188 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #189 typed="authentifier" prev="faut" final="authentifiée" outcome=autocorrected by=space branch=trie previews=22
TJ WHY #189 TRIE-CANDIDATES word="authentifier" winner="authentifiée" ranked=["authentifiée"(cost=0.55 freq=10133 ctx=0), "authentifiés"(cost=0.96 freq=4834 ctx=0), "authentifiées"(cost=1.55 freq=4834 ctx=0)]
TJ WHY #189 AUTOCORRECT branch=trie orig="authentifier" corr="authentifiée" prev="faut"
TJ WORD #190 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #190 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #191 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #191 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #192 typed="authentifiee" prev="est" final="authentifiée" outcome=autocorrected by=space branch=accent previews=22
TJ WHY #192 AUTOCORRECT branch=accent orig="authentifiee" corr="authentifiée" prev="est"
TJ WHY #192 NOTE bigram-rerank skipped (no evidence) for "authentifiee" prev="est", keeping "authentifiée"
TJ WORD #193 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #193 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #194 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #194 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #195 typed="authentifiees" prev="sont" final="authentifiées" outcome=autocorrected by=space branch=accent previews=24
TJ WHY #195 AUTOCORRECT branch=accent orig="authentifiees" corr="authentifiées" prev="sont"
TJ WHY #195 NOTE bigram-rerank skipped (no evidence) for "authentifiees" prev="sont", keeping "authentifiées"
TJ WORD #196 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #196 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #197 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #197 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #198 typed="authentifié" prev="a" final="authentifié" outcome=offered by=space previews=22
TJ WHY #198 TRIE-CANDIDATES word="authentifié" kept ranked=["authentique"(cost=1.55 freq=29220 ctx=0), "authenticité"(cost=1.45 freq=21961 ctx=0), "authentifiée"(cost=1.00 freq=10133 ctx=0), "authentifiés"(cost=1.00 freq=4834 ctx=0), "authentifiées"(cost=2.00 freq=4834 ctx=0)]
TJ WHY #198 AUTOCORRECT-SKIP word="authentifié" reason=ambiguous-candidates
TJ WHY #198 TRIE-CANDIDATES word="authentifié" kept ranked=[]
TJ WHY #198 AUTOCORRECT-SKIP word="authentifié" reason=no-trie-candidate
TJ WORD #199 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #199 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #200 typed="chouchoute" prev="Je" final="choucroute" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #200 TRIE-CANDIDATES word="chouchoute" winner="choucroute" ranked=["choucroute"(cost=0.98 freq=22362 ctx=0), "chouchoutée"(cost=1.00 freq=10552 ctx=0), "chuchote"(cost=2.00 freq=25480 ctx=0), "chochotte"(cost=1.80 freq=20481 ctx=0), "chouchou"(cost=2.00 freq=24571 ctx=0)]
TJ WHY #200 AUTOCORRECT branch=trie orig="chouchoute" corr="choucroute" prev="Je"
TJ WORD #201 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #201 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #202 typed="chouchoutes" prev="Tu" final="chouchoutée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #202 TRIE-CANDIDATES word="chouchoutes" winner="chouchoutée" ranked=["chouchoutée"(cost=0.65 freq=10552 ctx=0), "choucroute"(cost=1.98 freq=22362 ctx=0)]
TJ WHY #202 AUTOCORRECT branch=trie orig="chouchoutes" corr="chouchoutée" prev="Tu"
TJ WORD #203 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #203 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #204 typed="chouchoutez" prev="Vous" final="chouchoutée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #204 TRIE-CANDIDATES word="chouchoutez" winner="chouchoutée" ranked=["chouchoutée"(cost=0.55 freq=10552 ctx=0), "choucroute"(cost=1.98 freq=22362 ctx=0)]
TJ WHY #204 AUTOCORRECT branch=trie orig="chouchoutez" corr="chouchoutée" prev="Vous"
TJ WORD #205 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #205 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #206 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #206 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #207 typed="chouchouter" prev="faut" final="chouchoutée" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #207 TRIE-CANDIDATES word="chouchouter" winner="chouchoutée" ranked=["chouchoutée"(cost=0.55 freq=10552 ctx=0), "chuchoter"(cost=2.00 freq=23736 ctx=0), "choucroute"(cost=1.98 freq=22362 ctx=0)]
TJ WHY #207 AUTOCORRECT branch=trie orig="chouchouter" corr="chouchoutée" prev="faut"
TJ WORD #208 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #208 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #209 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #209 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #210 typed="chouchoutee" prev="est" final="chouchoutée" outcome=autocorrected by=space branch=accent previews=19
TJ WHY #210 AUTOCORRECT branch=accent orig="chouchoutee" corr="chouchoutée" prev="est"
TJ WHY #210 NOTE bigram-rerank skipped (no evidence) for "chouchoutee" prev="est", keeping "chouchoutée"
TJ WORD #211 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #211 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #212 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #212 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #213 typed="chouchoutees" prev="sont" final="chouchoutée" outcome=autocorrected by=space branch=trie previews=21
TJ WHY #213 TRIE-CANDIDATES word="chouchoutees" winner="chouchoutée" ranked=["chouchoutée"(cost=1.15 freq=10552 ctx=0)]
TJ WHY #213 AUTOCORRECT branch=trie orig="chouchoutees" corr="chouchoutée" prev="sont"
TJ WORD #214 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #214 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #215 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #215 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #216 typed="chouchouté" prev="a" final="choucroute" outcome=autocorrected by=space branch=trie previews=19
TJ WHY #216 TRIE-CANDIDATES word="chouchouté" winner="choucroute" ranked=["choucroute"(cost=1.13 freq=22362 ctx=0), "chouchoutée"(cost=1.00 freq=10552 ctx=0), "chouchou"(cost=2.00 freq=24571 ctx=0), "chochotte"(cost=1.95 freq=20481 ctx=0), "chuchoté"(cost=2.00 freq=19994 ctx=0)]
TJ WHY #216 AUTOCORRECT branch=trie orig="chouchouté" corr="choucroute" prev="a"
TJ WORD #217 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #217 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #218 typed="superpose" prev="Je" final="superposés" outcome=autocorrected by=space branch=trie previews=15
TJ WHY #218 TRIE-CANDIDATES word="superpose" winner="superposés" ranked=["superposés"(cost=1.15 freq=20353 ctx=0), "suppose"(cost=2.00 freq=39038 ctx=0), "supervise"(cost=1.40 freq=19000 ctx=0), "superposée"(cost=1.00 freq=9669 ctx=0), "supervisé"(cost=1.55 freq=16849 ctx=0)]
TJ WHY #218 AUTOCORRECT branch=trie orig="superpose" corr="superposés" prev="Je"
TJ WORD #219 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #219 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #220 typed="superposes" prev="Tu" final="superposés" outcome=autocorrected by=space branch=accent previews=17
TJ WHY #220 AUTOCORRECT branch=accent orig="superposes" corr="superposés" prev="Tu"
TJ WHY #220 NOTE bigram-rerank skipped (no evidence) for "superposes" prev="Tu", keeping "superposés"
TJ WORD #221 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #221 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #222 typed="superposez" prev="Vous" final="superposés" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #222 TRIE-CANDIDATES word="superposez" winner="superposés" ranked=["superposés"(cost=0.56 freq=20353 ctx=0), "superposée"(cost=0.55 freq=9669 ctx=0), "superposées"(cost=1.41 freq=18162 ctx=0), "supposez"(cost=2.00 freq=21715 ctx=0), "superposent"(cost=2.00 freq=17944 ctx=0)]
TJ WHY #222 AUTOCORRECT branch=trie orig="superposez" corr="superposés" prev="Vous"
TJ WORD #223 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #223 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #224 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #224 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #225 typed="superposer" prev="faut" final="superposés" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #225 TRIE-CANDIDATES word="superposer" winner="superposés" ranked=["superposés"(cost=0.96 freq=20353 ctx=0), "superposée"(cost=0.55 freq=9669 ctx=0), "superviser"(cost=1.40 freq=19229 ctx=0), "superposent"(cost=1.40 freq=17944 ctx=0), "supposer"(cost=2.00 freq=28886 ctx=0)]
TJ WHY #225 AUTOCORRECT branch=trie orig="superposer" corr="superposés" prev="faut"
TJ WORD #226 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #226 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #227 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #227 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #228 typed="superposee" prev="est" final="superposée" outcome=autocorrected by=space branch=accent previews=17
TJ WHY #228 AUTOCORRECT branch=accent orig="superposee" corr="superposée" prev="est"
TJ WHY #228 NOTE bigram-rerank skipped (no evidence) for "superposee" prev="est", keeping "superposée"
TJ WORD #229 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #229 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #230 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #230 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #231 typed="superposees" prev="sont" final="superposées" outcome=autocorrected by=space branch=accent previews=19
TJ WHY #231 AUTOCORRECT branch=accent orig="superposees" corr="superposées" prev="sont"
TJ WHY #231 NOTE bigram-rerank skipped (no evidence) for "superposees" prev="sont", keeping "superposées"
TJ WORD #232 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #232 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #233 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #233 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #234 typed="superposé" prev="a" final="superposés" outcome=autocorrected by=space branch=trie previews=17
TJ WHY #234 TRIE-CANDIDATES word="superposé" winner="superposés" ranked=["superposés"(cost=1.00 freq=20353 ctx=0), "superposée"(cost=1.00 freq=9669 ctx=0), "supervisé"(cost=1.40 freq=16849 ctx=0), "supposé"(cost=2.00 freq=30141 ctx=0), "supervise"(cost=1.55 freq=19000 ctx=0)]
TJ WHY #234 AUTOCORRECT branch=trie orig="superposé" corr="superposés" prev="a"
TJ WORD #235 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #235 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #236 typed="decale" prev="Je" final="décalé" outcome=autocorrected by=space branch=accent previews=9
TJ WHY #236 AUTOCORRECT branch=accent orig="decale" corr="décalé" prev="Je"
TJ WHY #236 NOTE bigram-rerank skipped (no evidence) for "decale" prev="Je", keeping "décalé"
TJ WORD #237 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #237 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #238 typed="decales" prev="Tu" final="décalés" outcome=autocorrected by=space branch=accent previews=11
TJ WHY #238 AUTOCORRECT branch=accent orig="decales" corr="décalés" prev="Tu"
TJ WHY #238 NOTE bigram-rerank skipped (no evidence) for "decales" prev="Tu", keeping "décalés"
TJ WORD #239 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #239 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #240 typed="decalez" prev="Vous" final="décalez" outcome=autocorrected by=space branch=accent previews=11
TJ WHY #240 AUTOCORRECT branch=accent orig="decalez" corr="décalez" prev="Vous"
TJ WHY #240 NOTE bigram-rerank skipped (no evidence) for "decalez" prev="Vous", keeping "décalez"
TJ WORD #241 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #241 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #242 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #242 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #243 typed="decaler" prev="faut" final="décaler" outcome=autocorrected by=space branch=accent previews=11
TJ WHY #243 AUTOCORRECT branch=accent orig="decaler" corr="décaler" prev="faut"
TJ WHY #243 NOTE bigram-rerank skipped (no evidence) for "decaler" prev="faut", keeping "décaler"
TJ WORD #244 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #244 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #245 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #245 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #246 typed="decalee" prev="est" final="décalée" outcome=autocorrected by=space branch=accent previews=11
TJ WHY #246 AUTOCORRECT branch=accent orig="decalee" corr="décalée" prev="est"
TJ WHY #246 NOTE bigram-rerank skipped (no evidence) for "decalee" prev="est", keeping "décalée"
TJ WORD #247 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #247 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #248 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #248 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #249 typed="decalees" prev="sont" final="décalées" outcome=autocorrected by=space branch=accent previews=13
TJ WHY #249 AUTOCORRECT branch=accent orig="decalees" corr="décalées" prev="sont"
TJ WHY #249 NOTE bigram-rerank skipped (no evidence) for "decalees" prev="sont", keeping "décalées"
TJ WORD #250 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #250 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #251 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #251 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #252 typed="decalé" prev="a" final="décalé" outcome=autocorrected by=space branch=accent previews=11
TJ WHY #252 AUTOCORRECT branch=accent orig="decalé" corr="décalé" prev="a"
TJ WHY #252 NOTE bigram-rerank skipped (no evidence) for "decalé" prev="a", keeping "décalé"
TJ WORD #253 typed="Je" prev=nil final="Je" outcome=kept by=space previews=2
TJ WHY #253 AUTOCORRECT-SKIP word="Je" reason=already-valid
TJ WORD #254 typed="utilise" prev="Je" final="utilise" outcome=kept by=space previews=11
TJ WHY #254 AUTOCORRECT-SKIP word="utilise" reason=already-valid
TJ WORD #255 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WHY #255 AUTOCORRECT-SKIP word="Tu" reason=already-valid
TJ WORD #256 typed="utilises" prev="Tu" final="utilises" outcome=kept by=space previews=12
TJ WHY #256 AUTOCORRECT-SKIP word="utilises" reason=already-valid
TJ WORD #257 typed="Vous" prev=nil final="Vous" outcome=kept by=space previews=6
TJ WHY #257 AUTOCORRECT-SKIP word="Vous" reason=already-valid
TJ WORD #258 typed="utilisez" prev="Vous" final="utilisez" outcome=kept by=space previews=12
TJ WHY #258 AUTOCORRECT-SKIP word="utilisez" reason=already-valid
TJ WORD #259 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #259 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #260 typed="faut" prev="Il" final="faut" outcome=kept by=space previews=5
TJ WHY #260 AUTOCORRECT-SKIP word="faut" reason=already-valid
TJ WORD #261 typed="utiliser" prev="faut" final="utiliser" outcome=kept by=space previews=12
TJ WHY #261 AUTOCORRECT-SKIP word="utiliser" reason=already-valid
TJ WORD #262 typed="Elle" prev=nil final="Elle" outcome=kept by=space previews=6
TJ WHY #262 AUTOCORRECT-SKIP word="Elle" reason=already-valid
TJ WORD #263 typed="est" prev="Elle" final="est" outcome=kept by=space previews=3
TJ WHY #263 AUTOCORRECT-SKIP word="est" reason=already-valid
TJ WORD #264 typed="utilisee" prev="est" final="utilisée" outcome=autocorrected by=space branch=accent previews=14
TJ WHY #264 AUTOCORRECT branch=accent orig="utilisee" corr="utilisée" prev="est"
TJ WHY #264 NOTE bigram-rerank skipped (no evidence) for "utilisee" prev="est", keeping "utilisée"
TJ WORD #265 typed="Elles" prev=nil final="Elles" outcome=kept by=space previews=7
TJ WHY #265 AUTOCORRECT-SKIP word="Elles" reason=already-valid
TJ WORD #266 typed="sont" prev="Elles" final="sont" outcome=kept by=space previews=5
TJ WHY #266 AUTOCORRECT-SKIP word="sont" reason=already-valid
TJ WORD #267 typed="utilisees" prev="sont" final="utilisées" outcome=autocorrected by=space branch=accent previews=16
TJ WHY #267 AUTOCORRECT branch=accent orig="utilisees" corr="utilisées" prev="sont"
TJ WHY #267 NOTE bigram-rerank skipped (no evidence) for "utilisees" prev="sont", keeping "utilisées"
TJ WORD #268 typed="Il" prev=nil final="Il" outcome=kept by=space previews=2
TJ WHY #268 AUTOCORRECT-SKIP word="Il" reason=already-valid
TJ WORD #269 typed="a" prev="Il" final="a" outcome=kept by=space previews=1
TJ WHY #269 AUTOCORRECT-SKIP word="a" reason=already-valid
TJ WORD #270 typed="utilisé" prev="a" final="utilisé" outcome=kept by=space previews=13
TJ WHY #270 AUTOCORRECT-SKIP word="utilisé" reason=already-valid
TJ WORD #271 typed="Visualises" prev=nil final="Visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #271 TRIE-CANDIDATES word="Visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WHY #271 AUTOCORRECT branch=trie orig="Visualises" corr="Visualisée" prev=nil
TJ WORD #272 typed="Visualisez" prev=nil final="Visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #272 TRIE-CANDIDATES word="Visualisez" winner="visualisée" ranked=["visualisée"(cost=0.55 freq=4834 ctx=0), "visualisées"(cost=1.41 freq=3050 ctx=0)]
TJ WHY #272 AUTOCORRECT branch=trie orig="Visualisez" corr="Visualisée" prev=nil
TJ WORD #273 typed="Visualisee" prev=nil final="Visualisée" outcome=autocorrected by=space branch=accent previews=17
TJ WHY #273 AUTOCORRECT branch=accent orig="Visualisee" corr="Visualisée" prev=nil
```

## Case 3: `visualisee` with the run's touch model (`fr-noisy`, 20 passes, `make_runs.py` seed 954), the words that came out as another form of the verb

```
TJ WORD #3 typed="Cisualisez" prev=nil final="Visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #3 TRIE-CANDIDATES word="Cisualisez" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #3 AUTOCORRECT branch=trie orig="Cisualisez" corr="Visualisée" prev=nil
TJ WHY #3 AUTOCORRECT branch=spatial orig="Cisualisez" corr="Visualisez" prev=nil
TJ WORD #4 typed="La" prev=nil final="La" outcome=kept by=space previews=2
TJ WORD #9 typed="visualises" prev="Tu" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #9 TRIE-CANDIDATES word="visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WHY #9 AUTOCORRECT branch=trie orig="visualises" corr="visualisée" prev="Tu"
TJ WHY #9 AUTOCORRECT branch=spatial orig="visualises" corr="visualisez" prev="Tu"
TJ WORD #10 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #18 typed="visualisee" prev="arts" final="visualiser" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #18 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="arts"
TJ WHY #18 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="arts", keeping "visualisée"
TJ WHY #18 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="arts"
TJ WORD #19 typed="hier" prev="visualiser" final="hier" outcome=kept by=space previews=5
TJ WORD #56 typed="visualisee" prev="carte" final="visualiser" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #56 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="carte"
TJ WHY #56 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="carte", keeping "visualisée"
TJ WHY #56 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="carte"
TJ WORD #57 typed="hier" prev="visualiser" final="hier" outcome=kept by=space previews=5
TJ WORD #64 typed="visualisee" prev="est" final="visualiser" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #64 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #64 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="est", keeping "visualisée"
TJ WHY #64 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="est"
TJ WORD #65 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WORD #79 typed="Visualizez" prev=nil final="Visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #79 TRIE-CANDIDATES word="Visualizez" winner="visualisée" ranked=["visualisée"(cost=0.96 freq=4834 ctx=0), "visualisées"(cost=1.82 freq=3050 ctx=0)]
TJ WHY #79 AUTOCORRECT branch=trie orig="Visualizez" corr="Visualisée" prev=nil
TJ WHY #79 AUTOCORRECT branch=spatial orig="Visualizez" corr="Visualisez" prev=nil
TJ WORD #80 typed="La" prev=nil final="La" outcome=kept by=space previews=2
TJ WORD #89 typed="visualisrz" prev="Vous" final="visualisez" outcome=autocorrected by=space branch=spatial previews=18
TJ WHY #89 TRIE-CANDIDATES word="visualisrz" kept ranked=["visualisée"(cost=1.40 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #89 AUTOCORRECT-SKIP word="visualisrz" reason=ambiguous-candidates
TJ WHY #89 AUTOCORRECT branch=spatial orig="visualisrz" corr="visualisez" prev="Vous"
TJ WORD #90 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #98 typed="Gisualisez" prev=nil final="Visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #98 TRIE-CANDIDATES word="Gisualisez" winner="visualisée" ranked=["visualisée"(cost=1.00 freq=4834 ctx=0), "visualisées"(cost=1.86 freq=3050 ctx=0)]
TJ WHY #98 AUTOCORRECT branch=trie orig="Gisualisez" corr="Visualisée" prev=nil
TJ WHY #98 AUTOCORRECT branch=spatial orig="Gisualisez" corr="Visualisez" prev=nil
TJ WORD #99 typed="La" prev=nil final="La" outcome=kept by=space previews=2
TJ WORD #102 typed="visualisee" prev="est" final="visualisez" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #102 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #102 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="est", keeping "visualisée"
TJ WHY #102 AUTOCORRECT branch=spatial orig="visualisee" corr="visualisez" prev="est"
TJ WORD #103 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WORD #115 typed="Vizualides" prev=nil final="Visualisés" outcome=autocorrected by=space branch=spatial previews=19
TJ WHY #115 TRIE-CANDIDATES word="Vizualides" kept ranked=["visualisée"(cost=1.46 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #115 AUTOCORRECT-SKIP word="Vizualides" reason=ambiguous-candidates
TJ WHY #115 AUTOCORRECT branch=spatial orig="Vizualides" corr="Visualisés" prev=nil
TJ WORD #116 typed="Visualisez" prev=nil final="Visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WORD #120 typed="visualisee" prev="est" final="visualisez" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #120 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #120 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="est", keeping "visualisée"
TJ WHY #120 AUTOCORRECT branch=spatial orig="visualisee" corr="visualisez" prev="est"
TJ WORD #121 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WORD #122 typed="visualises" prev="Tu" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #122 TRIE-CANDIDATES word="visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WHY #122 AUTOCORRECT branch=trie orig="visualises" corr="visualisée" prev="Tu"
TJ WHY #122 AUTOCORRECT branch=spatial orig="visualises" corr="visualisez" prev="Tu"
TJ WORD #123 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #145 typed="vidualiqez" prev="Vous" final="visualisez" outcome=autocorrected by=space branch=spatial previews=19
TJ WHY #145 TRIE-CANDIDATES word="vidualiqez" kept ranked=["visualisée"(cost=1.35 freq=4834 ctx=0)]
TJ WHY #145 AUTOCORRECT-SKIP word="vidualiqez" reason=ambiguous-candidates
TJ WHY #145 AUTOCORRECT branch=spatial orig="vidualiqez" corr="visualisez" prev="Vous"
TJ WORD #146 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #152 typed="Visualisee" prev=nil final="Visualisez" outcome=autocorrected by=space branch=accent,spatial previews=17
TJ WHY #152 AUTOCORRECT branch=accent orig="Visualisee" corr="Visualisée" prev=nil
TJ WHY #152 AUTOCORRECT branch=spatial orig="Visualisee" corr="Visualisez" prev=nil
TJ WORD #153 typed="Visualises" prev=nil final="Visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #153 TRIE-CANDIDATES word="Visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WORD #163 typed="visialisez" prev="Vous" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #163 TRIE-CANDIDATES word="visialisez" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #163 AUTOCORRECT branch=trie orig="visialisez" corr="visualisée" prev="Vous"
TJ WHY #163 AUTOCORRECT branch=spatial orig="visialisez" corr="visualisez" prev="Vous"
TJ WORD #164 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #170 typed="Vuqualisee" prev=nil final="Visualiser" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #170 TRIE-CANDIDATES word="Vuqualisee" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.95 freq=3050 ctx=0)]
TJ WHY #170 AUTOCORRECT branch=trie orig="Vuqualisee" corr="Visualisée" prev=nil
TJ WHY #170 AUTOCORRECT branch=spatial orig="Vuqualisee" corr="Visualiser" prev=nil
TJ WORD #171 typed="Visualises" prev=nil final="Visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WORD #177 typed="cisualisds" prev="Tu" final="visualisés" outcome=autocorrected by=space branch=spatial previews=18
TJ WHY #177 TRIE-CANDIDATES word="cisualisds" kept ranked=["visualisées"(cost=1.81 freq=3050 ctx=0), "visualisée"(cost=1.90 freq=4834 ctx=0)]
TJ WHY #177 AUTOCORRECT-SKIP word="cisualisds" reason=ambiguous-candidates
TJ WHY #177 AUTOCORRECT branch=spatial orig="cisualisds" corr="visualisés" prev="Tu"
TJ WORD #178 typed="ke" prev="visualisés" final="je" outcome=autocorrected by=space branch=trie previews=3
TJ WORD #204 typed="viqualisee" prev="carte" final="visualiser" outcome=autocorrected by=space branch=trie,spatial previews=19
TJ WHY #204 TRIE-CANDIDATES word="viqualisee" winner="visualisée" ranked=["visualisée"(cost=0.55 freq=4834 ctx=0), "visualisées"(cost=1.55 freq=3050 ctx=0)]
TJ WHY #204 AUTOCORRECT branch=trie orig="viqualisee" corr="visualisée" prev="carte"
TJ WHY #204 AUTOCORRECT branch=spatial orig="viqualisee" corr="visualiser" prev="carte"
TJ WORD #205 typed="hier" prev="visualiser" final="hier" outcome=kept by=space previews=5
TJ WORD #223 typed="visualisee" prev="carte" final="visualiser" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #223 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="carte"
TJ WHY #223 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="carte", keeping "visualisée"
TJ WHY #223 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="carte"
TJ WORD #224 typed="hier" prev="visualiser" final="hier" outcome=kept by=space previews=5
TJ WORD #225 typed="Visualisee" prev=nil final="Visualiser" outcome=autocorrected by=space branch=accent,spatial previews=17
TJ WHY #225 AUTOCORRECT branch=accent orig="Visualisee" corr="Visualisée" prev=nil
TJ WHY #225 AUTOCORRECT branch=spatial orig="Visualisee" corr="Visualiser" prev=nil
TJ WORD #226 typed="Visualises" prev=nil final="Visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #226 TRIE-CANDIDATES word="Visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WORD #237 typed="visualosez" prev="Vous" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #237 TRIE-CANDIDATES word="visualosez" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #237 AUTOCORRECT branch=trie orig="visualosez" corr="visualisée" prev="Vous"
TJ WHY #237 AUTOCORRECT branch=spatial orig="visualosez" corr="visualisez" prev="Vous"
TJ WORD #238 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #242 typed="bisualisee" prev="carte" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=17
TJ WHY #242 TRIE-CANDIDATES word="bisualisee" winner="visualisée" ranked=["visualisée"(cost=0.55 freq=4834 ctx=0), "visualisées"(cost=1.55 freq=3050 ctx=0)]
TJ WHY #242 AUTOCORRECT branch=trie orig="bisualisee" corr="visualisée" prev="carte"
TJ WHY #242 AUTOCORRECT branch=spatial orig="bisualisee" corr="visualisez" prev="carte"
TJ WORD #243 typed="hier" prev="visualisez" final="hier" outcome=kept by=space previews=5
TJ WORD #245 typed="Visualised" prev=nil final="Visualisés" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #245 TRIE-CANDIDATES word="Visualised" winner="visualisée" ranked=["visualisée"(cost=0.56 freq=4834 ctx=0), "visualisées"(cost=1.40 freq=3050 ctx=0)]
TJ WHY #245 AUTOCORRECT branch=trie orig="Visualised" corr="Visualisée" prev=nil
TJ WHY #245 AUTOCORRECT branch=spatial orig="Visualised" corr="Visualisés" prev=nil
TJ WORD #246 typed="Visialisez" prev=nil final="Visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #246 TRIE-CANDIDATES word="Visialisez" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #246 AUTOCORRECT branch=trie orig="Visialisez" corr="Visualisée" prev=nil
TJ WHY #246 AUTOCORRECT branch=spatial orig="Visialisez" corr="Visualisez" prev=nil
TJ WORD #247 typed="La" prev=nil final="La" outcome=kept by=space previews=2
TJ WORD #275 typed="vidualisez" prev="Vous" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=19
TJ WHY #275 TRIE-CANDIDATES word="vidualisez" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #275 AUTOCORRECT branch=trie orig="vidualisez" corr="visualisée" prev="Vous"
TJ WHY #275 AUTOCORRECT branch=spatial orig="vidualisez" corr="visualisez" prev="Vous"
TJ WORD #276 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #282 typed="Visualisee" prev=nil final="Visualiser" outcome=autocorrected by=space branch=accent,spatial previews=17
TJ WHY #282 AUTOCORRECT branch=accent orig="Visualisee" corr="Visualisée" prev=nil
TJ WHY #282 AUTOCORRECT branch=spatial orig="Visualisee" corr="Visualiser" prev=nil
TJ WORD #283 typed="Visualises" prev=nil final="Visualisée" outcome=autocorrected by=space branch=trie previews=18
TJ WHY #283 TRIE-CANDIDATES word="Visualises" winner="visualisée" ranked=["visualisée"(cost=0.65 freq=4834 ctx=0), "visualisées"(cost=1.00 freq=3050 ctx=0)]
TJ WORD #294 typed="visualiqez" prev="Vos" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #294 TRIE-CANDIDATES word="visualiqez" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #294 AUTOCORRECT branch=trie orig="visualiqez" corr="visualisée" prev="Vos"
TJ WHY #294 AUTOCORRECT branch=spatial orig="visualiqez" corr="visualisez" prev="Vos"
TJ WORD #295 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #307 typed="visualisee" prev="est" final="visualiser" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #307 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #307 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="est", keeping "visualisée"
TJ WHY #307 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="est"
TJ WORD #308 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WORD #309 typed="visuamises" prev="Tu" final="visualisés" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #309 TRIE-CANDIDATES word="visuamises" winner="visualisée" ranked=["visualisée"(cost=1.05 freq=4834 ctx=0), "visualisées"(cost=1.40 freq=3050 ctx=0)]
TJ WHY #309 AUTOCORRECT branch=trie orig="visuamises" corr="visualisée" prev="Tu"
TJ WHY #309 AUTOCORRECT branch=spatial orig="visuamises" corr="visualisés" prev="Tu"
TJ WORD #310 typed="le" prev="visualisés" final="le" outcome=kept by=space previews=2
TJ WORD #332 typed="vusualisez" prev="Vous" final="visualisez" outcome=autocorrected by=space branch=trie,spatial previews=17
TJ WHY #332 TRIE-CANDIDATES word="vusualisez" winner="visualisée" ranked=["visualisée"(cost=0.95 freq=4834 ctx=0), "visualisées"(cost=1.81 freq=3050 ctx=0)]
TJ WHY #332 AUTOCORRECT branch=trie orig="vusualisez" corr="visualisée" prev="Vous"
TJ WHY #332 AUTOCORRECT branch=spatial orig="vusualisez" corr="visualisez" prev="Vous"
TJ WORD #333 typed="le" prev="visualisez" final="le" outcome=kept by=space previews=2
TJ WORD #341 typed="Visjalisez" prev=nil final="Visualisez" outcome=autocorrected by=space branch=trie,spatial previews=18
TJ WHY #341 TRIE-CANDIDATES word="Visjalisez" winner="visualisée" ranked=["visualisée"(cost=0.96 freq=4834 ctx=0), "visualisées"(cost=1.82 freq=3050 ctx=0)]
TJ WHY #341 AUTOCORRECT branch=trie orig="Visjalisez" corr="Visualisée" prev=nil
TJ WHY #341 AUTOCORRECT branch=spatial orig="Visjalisez" corr="Visualisez" prev=nil
TJ WORD #342 typed="La" prev=nil final="La" outcome=kept by=space previews=2
TJ WORD #345 typed="visualisee" prev="est" final="visualiser" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #345 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #345 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="est", keeping "visualisée"
TJ WHY #345 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="est"
TJ WORD #346 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
TJ WORD #347 typed="visualiszs" prev="Tu" final="visualisés" outcome=autocorrected by=space branch=spatial previews=18
TJ WHY #347 TRIE-CANDIDATES word="visualiszs" kept ranked=["visualisées"(cost=1.40 freq=3050 ctx=0), "visualisée"(cost=1.50 freq=4834 ctx=0)]
TJ WHY #347 AUTOCORRECT-SKIP word="visualiszs" reason=ambiguous-candidates
TJ WHY #347 AUTOCORRECT branch=spatial orig="visualiszs" corr="visualisés" prev="Tu"
TJ WORD #348 typed="le" prev="visualisés" final="le" outcome=kept by=space previews=2
TJ WORD #364 typed="visualisee" prev="est" final="visualiser" outcome=autocorrected by=space branch=accent,spatial previews=18
TJ WHY #364 AUTOCORRECT branch=accent orig="visualisee" corr="visualisée" prev="est"
TJ WHY #364 NOTE bigram-rerank skipped (no evidence) for "visualisee" prev="est", keeping "visualisée"
TJ WHY #364 AUTOCORRECT branch=spatial orig="visualisee" corr="visualiser" prev="est"
TJ WORD #365 typed="Tu" prev=nil final="Tu" outcome=kept by=space previews=2
```
