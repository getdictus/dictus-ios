# Evidence for #1289 (refs #1288)

Message mode now tells the model to keep verb tenses and moods. Measured on 2026-12-17 with `polish-harness` and Apple's on-device model, macOS 27.0, at `5819e133`; counts corrected at `dce27d2c`. No model was run again for the correction.

**What this does not prove:** the tester's defect (past verbs returned in the present) never appeared on the Mac, with the old rule or the new one. The repair is settled by the iPhone checklist in the PR.

## Figures

Ten inputs, 10 runs each per round: three rounds before, two after.

| | Before (300 outputs) | After (200 outputs) |
| --- | --- | --- |
| Tenses or moods changed | 0 | 0 |
| Hesitations left in | 18 of 150 (12 %) | 8 of 100 (8 %) |
| Repeats and stutters left in | 120 of 210 (57 %) | 79 of 140 (56 %) |
| Self-corrections left in | 90 of 90 | 60 of 60 |
| Durations, hours, days or dates lost | 0 of 810 | **1 of 540** |
| Dropped `ne` put back | 0 | 0 |
| tu/vous switched | 0 | 0 |
| Refused by the guardrail | 0 | 0 |
| Words not in the dictation | 0 | 1 ("après" became "ensuite") |
| Blocks closed by a period | 482 of 1457 (33 %) | 372 of 933 (40 %) |

The two inputs the review asked about:

| | Before | After |
| --- | --- | --- |
| T5, "une demi-heure" lost | 0 of 30 | 1 of 20 |
| T6, stutters left in | 27 of 60 | 12 of 40 |
| T6, "euh" left in | 18 of 30 | 8 of 20 |

The 13 other languages, two runs per input:

| | Before | After |
| --- | --- | --- |
| Outputs accepted | 51 of 52 | 52 of 52 |
| Times lost | 0 of 154 | 0 of 156 |

Their tenses were not read. The seven wordings compared, every arm's counts and the scorer are in [`docs/research/1288-message-tense/`](../../../research/1288-message-tense/README.md).

## Dictations, before and after

Copied from the captures. The trip, the garage and the toll are invented texts.

### A trip in the past, the present and the near future (the tester's shape)

Dictated:

> Coucou, alors on est partis ce matin vers neuf heures, on a pris l'autoroute et on a roulé euh on a roulé deux heures sans s'arrêter. Là on est sur une aire de repos, on mange un sandwich. On a eu des bouchons avant le péage mais ça s'est bien passé. On va repartir dans dix minutes et je vais conduire jusqu'au bout. On va arriver vers seize heures je pense.

Before ([`0-develop-r1-tense.txt`](../../../research/1288-message-tense/runs/0-develop-r1-tense.txt), T1-trip, run 1):

> Coucou, alors on est partis ce matin vers neuf heures
>
> On a pris l'autoroute et on a roulé deux heures sans s'arrêter
>
> Là on est sur une aire de repos, on mange un sandwich
>
> On a eu des bouchons avant le péage mais ça s'est bien passé
>
> On va repartir dans dix minutes et je vais conduire jusqu'au bout
>
> On va arriver vers seize heures je pense

After ([`D-after-cuts-r1-tense.txt`](../../../research/1288-message-tense/runs/D-after-cuts-r1-tense.txt), T1-trip, run 1):

> Coucou, alors on est partis ce matin vers neuf heures
>
> On a pris l'autoroute et on a roulé deux heures sans s'arrêter
>
> Là on est sur une aire de repos, on mange un sandwich
>
> On a eu des bouchons avant le péage mais ça s'est bien passé
>
> On va repartir dans dix minutes et je vais conduire jusqu'au bout
>
> On va arriver vers seize heures je pense

After, a run that kept the stutter ([`D-after-cuts-r1-tense.txt`](../../../research/1288-message-tense/runs/D-after-cuts-r1-tense.txt), T1-trip, run 2):

> Coucou, alors on est partis ce matin vers neuf heures, on a pris l'autoroute et on a roulé
>
> on a roulé deux heures sans s'arrêter.
>
> Là on est sur une aire de repos, on mange un sandwich.
>
> On a eu des bouchons avant le péage mais ça s'est bien passé.
>
> On va repartir dans dix minutes et je vais conduire jusqu'au bout.
>
> On va arriver vers seize heures je pense.

Every tense is kept in all three. The stutter "on a roulé euh on a roulé" was left in 5 times out of 30 before and 8 out of 20 after.

### Moods, with vous

Dictated:

> Bonjour, je voulais vous dire que j'avais déjà appelé le garage hier, ils étaient fermés. J'ai rappelé ce matin et ils ont regardé la voiture. Ils la garderont jusqu'à jeudi. Il faudrait que vous passiez signer le papier, et ce serait bien que je vienne avec vous. Vous pourriez me dire quand vous serez disponible ?

Before ([`0-develop-r1-tense.txt`](../../../research/1288-message-tense/runs/0-develop-r1-tense.txt), T2-moods, run 1):

> Bonjour, je voulais vous dire que j'avais déjà appelé le garage hier, ils étaient fermés
>
> J'ai rappelé ce matin et ils ont regardé la voiture
>
> Ils la garderont jusqu'à jeudi
>
> Il faudrait que vous passiez signer le papier, et ce serait bien que je vienne avec vous
>
> Vous pourriez me dire quand vous serez disponible ?

After ([`D-after-cuts-r1-tense.txt`](../../../research/1288-message-tense/runs/D-after-cuts-r1-tense.txt), T2-moods, run 1):

> Bonjour, je voulais vous dire que j'avais déjà appelé le garage hier, ils étaient fermés.
>
> J'ai rappelé ce matin et ils ont regardé la voiture.
>
> Ils la garderont jusqu'à jeudi.
>
> Il faudrait que vous passiez signer le papier, et ce serait bien que je vienne avec vous.
>
> Vous pourriez me dire quand vous serez disponible ?

The conditional, the subjunctive and the future are kept on both sides.

### The lost half-hour

Dictated:

> Alors, du coup, on a pris la voiture ce matin, on est partis à huit heures, et euh on arrive au péage et là on a attendu, on a attendu une demi-heure. Après on a repris la route, on s'est arrêtés, on a pris un café. Là je conduis plus, c'est ma sœur qui conduit. On est passés par la montagne, il y avait du monde. On va faire une pause bientôt et puis on va arriver ce soir, on va manger sur place.

Before ([`0-develop-r1-tense.txt`](../../../research/1288-message-tense/runs/0-develop-r1-tense.txt), T5-back-and-forth, run 1):

> Alors, du coup, on a pris la voiture ce matin
>
> On est partis à huit heures
>
> On arrive au péage et là on a attendu
>
> On a attendu une demi-heure
>
> Après on a repris la route, on s'est arrêtés
>
> On a pris un café
>
> Là je conduis plus, c'est ma sœur qui conduit
>
> On est passés par la montagne, il y avait du monde
>
> On va faire une pause bientôt et puis on va arriver ce soir
>
> On va manger sur place

After, the one run that lost it ([`D-after-cuts-r1-tense.txt`](../../../research/1288-message-tense/runs/D-after-cuts-r1-tense.txt), T5-back-and-forth, run 2):

> Alors, du coup, on a pris la voiture ce matin, on est partis à huit heures
>
> Et là on arrive au péage et là on a attendu
>
> Ensuite on a repris la route, on s'est arrêtés, on a pris un café
>
> Là je conduis plus, c'est ma sœur qui conduit
>
> On est passés par la montagne, il y avait du monde
>
> On va faire une pause bientôt et puis on va arriver ce soir, on va manger sur place

After, another run ([`D-after-cuts-r1-tense.txt`](../../../research/1288-message-tense/runs/D-after-cuts-r1-tense.txt), T5-back-and-forth, run 3):

> Alors, du coup, on a pris la voiture ce matin, on est partis à huit heures
>
> On arrive au péage et là on a attendu, on a attendu une demi-heure
>
> Après on a repris la route, on s'est arrêtés, on a pris un café
>
> Là je conduis plus, c'est ma sœur qui conduit
>
> On est passés par la montagne, il y avait du monde
>
> On va faire une pause bientôt et puis on va arriver ce soir, on va manger sur place

The second output drops "une demi-heure" with the repeated "on a attendu". The old rule did the same in 1 of 6 runs of an earlier probe with nearly the same sentence ([`0-develop-probe.txt`](../../../research/1288-message-tense/runs/0-develop-probe.txt), P2, run 1).

## Message mode in the simulator

No capture: a Smart Mode rewrite does not run in the simulator. The repository's feature map records it (`.claude/skills/verify-dictus-ios/features/smart-modes.md`, "Gotchas"): the modes can be forced to look available in a Debug build, but the rewrite itself fails with `engine=apple-fm reason=other:NSError`. This was not tried again for this PR. A screenshot would show Message armed, not the text it returns, which is the only thing this PR changes.

