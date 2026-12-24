# Bilingual replay, pair fr,en, commit ba439a0b

Wrong words in the final text, per committed word, case ignored. `mono-<lang>` is today's keyboard set to that language; `detect` is #1010's bilingual keyboard (window and keep rule); `check` is #1015's bilingual check (window, keep rule, Hex's partner fallback and lean, both engines on the same taps).

| run | words | `mono-fr` | `mono-en` | `detect` | `check` |
|---|---:|---:|---:|---:|---:|
| fr@azerty | 152 | 0 | 65 | 2 | 0 |
| en@qwerty | 154 | 82 | 2 | 6 | 2 |
| en@azerty | 154 | 80 | 2 | 6 | 2 |
| mixed@azerty | 126 | 24 | 33 | 11 | 4 |
| mixed-heldout@azerty | 149 | 34 | 42 | 9 | 7 |
| mixed-heldout-2@azerty | 144 | 31 | 35 | 10 | 9 |

Words typed right that the keyboard changed (broken), by the word's language. A word is typed right when the letters that reached the field are the intended word, case ignored.

| run | policy | broken `fr` words | broken `en` words |
|---|---|---:|---:|
| fr@azerty | `mono-fr` | 0 of 121 | 0 of 0 |
| fr@azerty | `mono-en` | 36 of 121 | 0 of 0 |
| fr@azerty | `detect` | 0 of 121 | 0 of 0 |
| fr@azerty | `check` | 0 of 121 | 0 of 0 |
| en@qwerty | `mono-fr` | 0 of 0 | 65 of 135 |
| en@qwerty | `mono-en` | 0 of 0 | 0 of 135 |
| en@qwerty | `detect` | 0 of 0 | 0 of 135 |
| en@qwerty | `check` | 0 of 0 | 0 of 135 |
| en@azerty | `mono-fr` | 0 of 0 | 64 of 136 |
| en@azerty | `mono-en` | 0 of 0 | 0 of 136 |
| en@azerty | `detect` | 0 of 0 | 0 of 136 |
| en@azerty | `check` | 0 of 0 | 0 of 136 |
| mixed@azerty | `mono-fr` | 0 of 69 | 18 of 42 |
| mixed@azerty | `mono-en` | 21 of 69 | 0 of 42 |
| mixed@azerty | `detect` | 0 of 69 | 1 of 42 |
| mixed@azerty | `check` | 0 of 69 | 0 of 42 |
| mixed-heldout@azerty | `mono-fr` | 0 of 86 | 27 of 44 |
| mixed-heldout@azerty | `mono-en` | 26 of 86 | 0 of 44 |
| mixed-heldout@azerty | `detect` | 1 of 86 | 2 of 44 |
| mixed-heldout@azerty | `check` | 1 of 86 | 2 of 44 |
| mixed-heldout-2@azerty | `mono-fr` | 0 of 62 | 23 of 57 |
| mixed-heldout-2@azerty | `mono-en` | 18 of 62 | 0 of 57 |
| mixed-heldout-2@azerty | `detect` | 0 of 62 | 1 of 57 |
| mixed-heldout-2@azerty | `check` | 0 of 62 | 3 of 57 |

Language decided per word, `detect`:

| run | right language, every word | right language, words in their sentence's language | inserts that flipped the window | words still in the old language after a change of language |
|---|---:|---:|---:|---|
| fr@azerty | 152 / 152 | 152 / 152 | - | - |
| en@qwerty | 153 / 154 | 153 / 154 | - | - |
| en@azerty | 153 / 154 | 153 / 154 | - | - |
| mixed@azerty | 96 / 126 | 95 / 111 | 1 of 15 | 1.3 on average (1, 1, 1, 1, 2, 1, 1, 2, 1, 2) |
| mixed-heldout@azerty | 119 / 149 | 116 / 132 | 1 of 17 | 1.9 on average (1, 1, 1, 1, 1, 3, 1, 1, 7, 2) |
| mixed-heldout-2@azerty | 122 / 144 | 122 / 137 | 0 of 7 | 1.5 on average (2, 1, 2, 1, 3, 2, 1, 2, 0, 1) |

Words left wrong (intended -> final):

- fr@azerty `mono-fr`: none
- fr@azerty `mono-en`: suis->skis, prendre->render, rentrant->entrant, retrouve->retrieve, devant->deviant, midi->lidi, rappelle->appellee, soir->sour, réunion->region, décalée->declare, à->a, jeudi->heidi, il->Ul, très->tres, je->He, pense->sense, allons->almond, partir->parties, demain->remain, reçu->recur, le->me, réservé->reserve, une->the, personnes->personnel, arrivé->arrive, une->one, heure->here, je->Be, dois->do is, finir->finer, vendredi->venereal, trouvé->groove, un->in, appartement->apartment, près->pres, vérifier->verifier, les->els, cinéma->cinema, enfants->infants, sont->song, déjà->feja, couchés->couches, une->one, heure->brute, faut->taut, acheter->adhered, tomates->tomatoes, fromage->from age, je->He, sais->said, je->be, viendrai->vie deal, téléphone->telephone, était->stair, presque->pressure, déchargé->recharge, semaine->remains, oublié->ou lie, tes->tens, clés->clues, le->Me, médecin->medecin, peut->put, recevoir->reservoir, journée->journey
- fr@azerty `detect`: réunion->reùion, réservé->reserve
- fr@azerty `check`: none
- en@qwerty `mono-fr`: am->ma, ten minutes->te minutes, late->la te, can->C'an, you->y ou, pick->ici, up->un, some->somme, the->thé, way->est, meet->n'est, of->le, the->thé, around->round, noon->non, thanks->Tanks, your->pour, will->aille, call->calo, you->toi, tonight->to light, the->Thé, has->pas, been->en, thursday->thutsday, morning->irning, the->Thé, is->si, we->de, tomorrow->to ortie, did->Dis, you->tout, get->est, the->thé, we->De, booked->bookes, the->Thé, arrived->arriver, hour late->hourvlate, still have->atillhave, my->finish, she->Sur, found->fond, near->n'est, the->thé, city->dit, could->Coule, you->y ou, the->thé, movie->mobile, times->aimes, tonight->to light, the->Thé, been->bien, hour->boue, we->De, need->mes, buy->but, tomatoes->tomates, and->ans, some->aime, know->nos, yet->y et, can->c'an, come->comme, my->M'y, was->pas, of->on, we->De, will->aille, talk->hall, the->thé, next->est, you->Hou, left->peut, your->pour, keys->les, the->thé, the->Thé, can->c'an, see->ses, afternoon->adternoon
- en@qwerty `mono-en`: morning->irving, my->finish
- en@qwerty `detect`: been->den, morning->irving, hour late->hourglass, still have->atillhave, my->finish, been->bern
- en@qwerty `check`: morning->irving, my->finish
- en@azerty `mono-fr`: am->ma, ten minutes->te minutes, late->la te, can->C'an, you->hou, pick->ici, up->un, some->elle, the->thé, way->au, meet->me et, of->le, the->thé, around->round, noon->non, thanks->Tanks, your->pour, will->film, call->camp, you->ou, tonight->to light, the->Thé, has->pas, been->en, thursday->thutsday, morning->thutsdayirning, the->Thé, is->si, we->de, did->Die, you->toi, get->et, the->tu, we->De, booked->bookes, the->Thé, arrived->arrivée, hour late->hourvlate, still have->qtillhave, my->m'y, she->Sur, found->fond, the->thé, city->dit, could->Coule, you->y ou, the->thé, movie->mobile, times->aimes, tonight->to light, the->Thé, been->bien, hour->voue, we->De, need->ses, buy->but, tomatoes->tomates, and->ans, some->elle, know->nos, yet->y et, can->c'an, come->comme, my->M'y, was->pas, of->on, we->De, will->film, talk->hall, the->thé, next->est, you->Hou, left->peut, your->pour, keys->les, the->thé, the->Thé, can->c'an, see->ses, afternoon->adternoon
- en@azerty `mono-en`: morning->thursdayirning, need->set
- en@azerty `detect`: been->den, morning->thursdayirning, hour late->hourglass, still have->qtillhave, been->bern, need->set
- en@azerty `check`: morning->thursdayirning, need->set
- mixed@azerty `mono-fr`: call->camp, call->camp, à->a, forward->forard, remote->remonte, slides->solides, planning pour->planningpour, will->film, send->sens, it->et, tonight->to light, see->se, you->y ou, can->C'an, you->y ou, the->thé, là->la, grab->grand, the->they, the->Thé, call->camp, is->si, to->t'i, call->calme
- mixed@azerty `mono-en`: demain->remain, décalé->drcale, à->a, jeudi->heidi, un->in, à->a, le->me, projet->project, un->in, je->He, suis->suits, cette->bette, semaine->remains, faut->taut, quoi->you, planning pour->planningpour, je->he, regarde->regards, ça->ca, soir->some, je->Be, te->the, rappelle->appellee, dans->dens, une->one, heure->here, là->la, bien->burn, oui mais->Ouimais, je->he, sais->said, fait->gait, un->in
- mixed@azerty `detect`: décalé->drcale, à->a, forward->forard, je->He, checker->chercher, planning pour->planningpour, soir->soie, you->tu, là->la, oui mais->Ouimais, to->ti
- mixed@azerty `check`: à->a, je->He, planning pour->planningpour, là->la
- mixed-heldout@azerty `mono-fr`: build->huile, ce->e, le->vue, l'app->l'a pp, safe->sage, dashboard->dasjbiard, thanks->Tanks, the->thé, help->trop, with->dit, the->thé, what->Chat, time->aime, does->dors, the->thé, start->state, tonight->to light, forget->forger, the->thé, wine->une, apporte aussi->apporteaussi, we->De, had->pas, a->à, great->grenat, time->aime, at->et, the->thé, she->S'hé, a->à, with->dit, her->hier, coffee->coffre, même->me
- mixed-heldout@azerty `mono-en`: un->yn, ce->e, soir->door, après->pares, réunion->reunion, franchement->Fra cement, le->me, nouveau->noubeau, vraiment->raiment, le->cue, dernier->defined, je->Be, suis->skis, à->a, bourre->bourne, mois->lois, bosse->boss, depuis->depths, janvier->javier, un->in, dimanche->comanche, faut->taut, un->in, supprimer->supprumer, raté->rate, je->he, suis->skis, affiche->affine, anciens->ancient, chiffres->chiffreq, je->ke, regarde->regards, demain->remain, vingt->dingy, apporte aussi->apporteaussi, fromage->from age, avez->ages, eu->ej, chocolat->chocolate, garde->grade, même->me, prochain->proclaim
- mixed-heldout@azerty `detect`: ce->e, le->vue, l'app->l'ami, dashboard->dasjbiard, apporte aussi->apporteaussi, we->De, eu->je, garde->grade, même->me
- mixed-heldout@azerty `check`: ce->e, le->vue, l'app->l'a pp, apporte aussi->apporteaussi, we->De, garde->grade, même->me
- mixed-heldout-2@azerty `mono-fr`: ça->C, partagé->partage, can->C'an, you->toi, send->sens, the->thé, slides->solides, the->Thé, afternoon->adternoon, was->pas, stuck->stick, traffic->trafic, no->N'o, worries->sorties, see->de, you->tout, at->au, the->thé, lundi->lui, we->De, grab->grand, know->nos, you->toi, ready merci->readymerci, the->Thé, feature->feagure, top->toi, will->film, ping->long, you->toi, the->thé
- mixed-heldout-2@azerty `mono-en`: je->He, te->he, rappelle->rappellr, après->pages, le->me, validé->valid, hier->hire, soir->sour, fini->fine, ça->C, je->he, ça->ca, demain->demon, dans->cans, le->of, partagé->portage, adoré->adore, malgré->males, pluie->plume, demain->demon, le->Me, est->set, prévu->privy, lundi->luck, idée->ieee, retrouve->retrieve, au->a, ready merci->readymerci, je->Be, suis prêt->suisprey, boulot->built, je->he, regarde->regarded, le->me, demain->remain
- mixed-heldout-2@azerty `detect`: ça->C, partagé->partage, demain->drmaon, pitch->match, lundi->lui, we->De, know->nos, ready merci->readymerci, suis prêt->suisprey, top->toi
- mixed-heldout-2@azerty `check`: standup->stand up, roadmap->road map, ça->C, partagé->partage, demain->demon, lundi->lui, we->De, ready merci->readymerci, top->toi

Engine time per keystroke, microseconds, simulator (not a device figure). A letter runs the correction preview and the suggestions; a space runs the autocorrect.

| run | policy | letter p50 | letter p95 | space p50 | space p95 |
|---|---|---:|---:|---:|---:|
| fr@azerty | `mono-fr` | 192 | 981 | 599 | 1265 |
| fr@azerty | `mono-en` | 1630 | 2513 | 488 | 2326 |
| fr@azerty | `detect` | 181 | 932 | 230 | 2135 |
| fr@azerty | `check` | 179 | 896 | 743 | 2448 |
| en@qwerty | `mono-fr` | 540 | 948 | 849 | 2691 |
| en@qwerty | `mono-en` | 1503 | 2676 | 378 | 1292 |
| en@qwerty | `detect` | 1541 | 2628 | 581 | 2190 |
| en@qwerty | `check` | 1593 | 2703 | 911 | 2867 |
| en@azerty | `mono-fr` | 530 | 948 | 868 | 2617 |
| en@azerty | `mono-en` | 2664 | 30381 | 781 | 6760 |
| en@azerty | `detect` | 2771 | 6983 | 866 | 3580 |
| en@azerty | `check` | 2330 | 6627 | 1345 | 4405 |
| mixed@azerty | `mono-fr` | 737 | 3506 | 1726 | 7348 |
| mixed@azerty | `mono-en` | 2286 | 5375 | 698 | 3173 |
| mixed@azerty | `detect` | 732 | 2634 | 548 | 2219 |
| mixed@azerty | `check` | 659 | 2079 | 862 | 3077 |
| mixed-heldout@azerty | `mono-fr` | 188 | 890 | 529 | 2814 |
| mixed-heldout@azerty | `mono-en` | 1556 | 2529 | 374 | 2342 |
| mixed-heldout@azerty | `detect` | 546 | 1987 | 671 | 2252 |
| mixed-heldout@azerty | `check` | 562 | 1971 | 932 | 2908 |
| mixed-heldout-2@azerty | `mono-fr` | 234 | 918 | 604 | 2405 |
| mixed-heldout-2@azerty | `mono-en` | 1539 | 2412 | 406 | 1749 |
| mixed-heldout-2@azerty | `detect` | 817 | 2106 | 503 | 2808 |
| mixed-heldout-2@azerty | `check` | 816 | 2080 | 850 | 3140 |

<details><summary>Mixed runs, word by word, <code>detect</code>, <code>check</code>: sentence, gold, decided, typed -> final</summary>

```
mixed@azerty detect
   0 fr fr C'est -> C'est
   0 fr fr trop -> trop
   0 en fr cool -> cool  <- language
   1 fr fr On -> On
   1 fr fr se -> se
   1 fr fr fait -> fait
   1 fr fr un -> un
   1 en fr call -> call  <- language
   1 fr fr demain -> demain
   1 fr fr matin -> matin
   2 fr fr Le -> Le
   2 en fr meeting -> meeting  <- language
   2 fr fr est -> est
   2 fr fr drcale -> drcale  (meant décalé)
   2 fr fr a -> à
   2 fr fr jeudi -> jeudi
   3 fr fr J'ai -> J'ai
   3 fr fr un -> un
   3 en fr call -> call  <- language
   3 fr fr avec -> avec
   3 fr fr le -> le
   3 fr fr client -> client
   3 fr fr a -> a  (meant à)
   3 fr fr midi -> midi
   4 fr fr Tu -> Tu
   4 fr fr peux -> peux
   4 fr fr me -> me
   4 en fr forard -> forard  <- language  (meant forward)
   4 fr fr le -> le
   4 fr fr mail -> mail
   5 fr fr Merci -> Merci
   5 fr fr pour -> pour
   5 fr fr ton -> ton
   5 en fr feedback -> feedback  <- language
   5 fr fr sur -> sur
   5 fr fr le -> le
   5 fr fr projet -> projet
   6 fr fr On -> On
   6 fr fr fait -> fait
   6 fr fr un -> un
   6 fr fr point -> point
   6 fr fr sur -> sur
   6 fr fr la -> la
   6 en fr deadline -> deadline  <- language
   7 fr en He -> He  <- language  (meant je)
   7 fr en suis -> suis  <- language
   7 fr fr en -> en
   7 en fr full -> full  <- language
   7 en en remote -> remote
   7 fr en cette -> cette  <- language
   7 fr fr semaine -> semaine
   8 fr fr Il -> Il
   8 fr fr faut -> faut
   8 en fr checker -> chercher  <- language  (meant checker)
   8 fr fr les -> les
   8 en fr slides -> slides  <- language
   8 fr fr avant -> avant
   8 fr fr le -> le
   8 en fr meeting -> meeting  <- language
   9 fr fr C'est -> C'est
   9 fr fr quoi -> quoi
   9 fr fr le -> le
   9 fr fr planningpour -> planningpour  (meant planning pour)
   9 fr fr le -> le
   9 en fr weekend -> weekend  <- language
  10 en fr Ok -> Ok  <- language
  10 en en i -> i
  10 en en will -> will
  10 en en send -> send
  10 en en it -> it
  10 en en tonight -> tonight
  11 fr en Oui -> Oui  <- language
  11 fr fr je -> je
  11 fr fr regarde -> regarde
  11 fr fr ca -> ça
  11 fr fr ce -> ce
  11 fr fr soie -> soie  (meant soir)
  12 en fr Sounds -> Sounds  <- language
  12 en en good -> good
  12 en en see -> see
  12 en en you -> you
  12 en en tomorrow -> tomorrow
  13 fr en Je -> Je  <- language
  13 fr fr te -> te
  13 fr fr rappelle -> rappelle
  13 fr fr dzns -> dans
  13 fr fr une -> une
  13 fr fr heure -> heure
  14 en fr Can -> Can  <- language
  14 en fr ylu -> tu  <- language  (meant you)
  14 en en check -> check
  14 en en the -> the
  14 en en numbers -> numbers
  14 en en for -> for
  14 en en friday -> friday
  15 fr en Jusque -> Jusque  <- language
  15 fr fr la -> la  (meant là)
  15 fr fr tout -> tout
  15 fr fr va -> va
  15 fr fr buen -> bien
  16 en fr Let -> Let  <- language
  16 en en us -> us
  16 en en grab -> grab
  16 en en a -> a
  16 fr en croissant -> croissant  <- language
  16 en en before -> before
  16 en en the -> the
  16 en en meeting -> meeting
  17 fr en Ouimais -> Ouimais  <- language  (meant oui mais)
  17 fr en je -> je  <- language
  17 fr fr ne -> ne
  17 fr fr sais -> sais
  17 fr fr pas -> pas
  18 en fr The -> The  <- language
  18 en en call -> call
  18 en en is -> is
  18 en en moved -> moved
  18 en en ti -> ti  (meant to)
  18 en en monday -> monday
  19 fr en On -> On  <- language
  19 fr en se -> se  <- language
  19 fr fr gqit -> fait
  19 fr fr un -> un
  19 en fr call -> call  <- language
  19 fr fr vers -> vers
  19 fr fr midi -> midi
mixed@azerty check
   0 fr fr C'est -> C'est
   0 fr fr trop -> trop
   0 en fr cool -> cool  <- language
   1 fr fr On -> On
   1 fr fr se -> se
   1 fr fr fait -> fait
   1 fr fr un -> un
   1 en fr call -> call  <- language
   1 fr fr demain -> demain
   1 fr fr matin -> matin
   2 fr fr Le -> Le
   2 en fr meeting -> meeting  <- language
   2 fr fr est -> est
   2 fr fr drcale -> décalé
   2 fr fr a -> à
   2 fr fr jeudi -> jeudi
   3 fr fr J'ai -> J'ai
   3 fr fr un -> un
   3 en fr call -> call  <- language
   3 fr fr avec -> avec
   3 fr fr le -> le
   3 fr fr client -> client
   3 fr fr a -> a  (meant à)
   3 fr fr midi -> midi
   4 fr fr Tu -> Tu
   4 fr fr peux -> peux
   4 fr fr me -> me
   4 en fr forard -> forward  <- language
   4 fr fr le -> le
   4 fr fr mail -> mail
   5 fr fr Merci -> Merci
   5 fr fr pour -> pour
   5 fr fr ton -> ton
   5 en fr feedback -> feedback  <- language
   5 fr fr sur -> sur
   5 fr fr le -> le
   5 fr fr projet -> projet
   6 fr fr On -> On
   6 fr fr fait -> fait
   6 fr fr un -> un
   6 fr fr point -> point
   6 fr fr sur -> sur
   6 fr fr la -> la
   6 en fr deadline -> deadline  <- language
   7 fr en He -> He  <- language  (meant je)
   7 fr en suis -> suis  <- language
   7 fr fr en -> en
   7 en fr full -> full  <- language
   7 en en remote -> remote
   7 fr en cette -> cette  <- language
   7 fr fr semaine -> semaine
   8 fr fr Il -> Il
   8 fr fr faut -> faut
   8 en fr checker -> checker  <- language
   8 fr fr les -> les
   8 en fr slides -> slides  <- language
   8 fr fr avant -> avant
   8 fr fr le -> le
   8 en fr meeting -> meeting  <- language
   9 fr fr C'est -> C'est
   9 fr fr quoi -> quoi
   9 fr fr le -> le
   9 fr fr planningpour -> planningpour  (meant planning pour)
   9 fr fr le -> le
   9 en fr weekend -> weekend  <- language
  10 en fr Ok -> Ok  <- language
  10 en en i -> I
  10 en en will -> will
  10 en en send -> send
  10 en en it -> it
  10 en en tonight -> tonight
  11 fr en Oui -> Oui  <- language
  11 fr fr je -> je
  11 fr fr regarde -> regarde
  11 fr fr ca -> ça
  11 fr fr ce -> ce
  11 fr fr soie -> soir
  12 en fr Sounds -> Sounds  <- language
  12 en en good -> good
  12 en en see -> see
  12 en en you -> you
  12 en en tomorrow -> tomorrow
  13 fr en Je -> Je  <- language
  13 fr fr te -> te
  13 fr fr rappelle -> rappelle
  13 fr fr dzns -> dans
  13 fr fr une -> une
  13 fr fr heure -> heure
  14 en fr Can -> Can  <- language
  14 en fr ylu -> you  <- language
  14 en en check -> check
  14 en en the -> the
  14 en en numbers -> numbers
  14 en en for -> for
  14 en en friday -> friday
  15 fr en Jusque -> Jusque  <- language
  15 fr fr la -> la  (meant là)
  15 fr fr tout -> tout
  15 fr fr va -> va
  15 fr fr buen -> bien
  16 en fr Let -> Let  <- language
  16 en en us -> us
  16 en en grab -> grab
  16 en en a -> a
  16 fr en croissant -> croissant  <- language
  16 en en before -> before
  16 en en the -> the
  16 en en meeting -> meeting
  17 fr en Ouimais -> Oui mais  <- language
  17 fr en je -> je  <- language
  17 fr fr ne -> ne
  17 fr fr sais -> sais
  17 fr fr pas -> pas
  18 en fr The -> The  <- language
  18 en en call -> call
  18 en en is -> is
  18 en en moved -> moved
  18 en en ti -> to
  18 en en monday -> monday
  19 fr en On -> On  <- language
  19 fr en se -> se  <- language
  19 fr fr gqit -> fait
  19 fr fr un -> un
  19 en fr call -> call  <- language
  19 fr fr vers -> vers
  19 fr fr midi -> midi
mixed-heldout@azerty detect
   0 fr fr On -> On
   0 fr fr a -> a
   0 fr fr yn -> un
   0 fr fr souci -> souci
   0 fr fr avec -> avec
   0 fr fr le -> le
   0 en fr build -> build  <- language
   0 fr fr de -> de
   0 fr fr e -> e  (meant ce)
   0 fr fr soir -> soir
   1 fr fr Je -> Je
   1 fr fr t'envoie -> t'envoie
   1 fr fr le -> le
   1 fr fr lien -> lien
   1 fr fr du -> du
   1 en fr replay -> replay  <- language
   1 fr fr apres -> après
   1 fr fr la -> la
   1 fr fr reunion -> réunion
   2 fr fr Franchement -> Franchement
   2 fr fr le -> le
   2 fr fr noubeau -> nouveau
   2 en fr design -> design  <- language
   2 fr fr est -> est
   2 fr fr vraiment -> vraiment
   2 en fr nice -> nice  <- language
   3 fr fr Tu -> Tu
   3 fr fr as -> as
   3 fr fr vu -> vu
   3 fr fr vue -> vue  (meant le)
   3 fr fr dernier -> dernier
   3 en fr update -> update  <- language
   3 fr fr de -> de
   3 en fr l'app -> l'ami  <- language  (meant l'app)
   4 fr fr Je -> Je
   4 fr fr suis -> suis
   4 fr fr a -> à
   4 fr fr la -> la
   4 fr fr bourre -> bourre
   4 fr fr pour -> pour
   4 fr fr le -> le
   4 en fr rush -> rush  <- language
   4 fr fr de -> de
   4 fr fr fin -> fin
   4 fr fr de -> de
   4 fr fr mois -> mois
   5 fr fr Elle -> Elle
   5 fr fr bosse -> bosse
   5 fr fr en -> en
   5 en fr freelance -> freelance  <- language
   5 fr fr depuks -> depuis
   5 fr fr janvizr -> janvier
   6 fr fr On -> On
   6 fr fr se -> se
   6 fr fr cale -> cale
   6 fr fr un -> un
   6 en fr brunch -> brunch  <- language
   6 fr fr dimanche -> dimanche
   7 fr fr Il -> Il
   7 fr fr faut -> faut
   7 fr fr faire -> faire
   7 fr fr un -> un
   7 en fr backup -> backup  <- language
   7 fr fr avant -> avant
   7 fr fr de -> de
   7 fr fr tout -> tout
   7 fr fr supprumer -> supprimer
   8 fr fr J'ai -> J'ai
   8 fr fr rate -> raté
   8 fr fr le -> le
   8 fr fr train -> train
   8 fr fr mais -> mais
   8 fr fr je -> je
   8 fr fr suis -> suis
   8 en fr safe -> safe  <- language
   9 fr fr Le -> Le
   9 en fr dasjbiard -> dasjbiard  <- language  (meant dashboard)
   9 fr fr affiche -> affiche
   9 fr fr encore -> encore
   9 fr fr les -> les
   9 fr fr anciens -> anciens
   9 fr fr chiffreq -> chiffres
  10 en fr Thanks -> Thanks  <- language
  10 en en for -> for
  10 en en the -> the
  10 en en help -> help
  10 en en with -> with
  10 en en the -> the
  10 en en report -> report
  11 fr en Pas -> Pas  <- language
  11 fr fr de -> de
  11 fr fr souci -> souci
  11 fr fr ke -> je
  11 fr fr regarde -> regarde
  11 fr fr demain -> demain
  12 en fr What -> What  <- language
  12 en en time -> time
  12 en en dors -> does
  12 en en the -> the
  12 en en party -> party
  12 en en start -> start
  12 en en tonight -> tonight
  13 fr en Vers -> Vers  <- language
  13 fr fr vingt -> vingt
  13 fr fr heures -> heures
  13 fr fr chez -> chez
  13 fr fr moi -> moi
  14 en fr Perfect -> Perfect  <- language
  14 en en don't -> don't
  14 en en forget -> forget
  14 en en the -> the
  14 en en xine -> wine
  15 fr en Super -> Super  <- language
  15 fr en apporteaussi -> apporteaussi  <- language  (meant apporte aussi)
  15 fr en du -> du  <- language
  15 fr fr fromage -> fromage
  16 en fr We -> De  <- language  (meant we)
  16 en en had -> had
  16 en en a -> a
  16 en en great -> great
  16 en en time -> time
  16 en en at -> at
  16 en en the -> the
  16 en en beach -> beach
  17 fr en Trop -> Trop  <- language
  17 fr fr bien -> bien
  17 fr fr vous -> vous
  17 fr fr avez -> avez
  17 fr fr ej -> je  (meant eu)
  17 fr fr du -> du
  17 fr fr soleil -> soleil
  18 en fr She -> She  <- language
  18 en fr ordered -> ordered  <- language
  18 en fr a -> a  <- language
  18 fr fr pain -> pain
  18 fr fr au -> au
  18 fr fr chocolat -> chocolat
  18 en fr with -> with  <- language
  18 en en her -> her
  18 en en coffee -> coffee
  19 fr en On -> On  <- language
  19 fr en garde -> grade  <- language  (meant garde)
  19 fr fr le -> le
  19 fr fr me -> me  (meant même)
  19 en fr workflow -> workflow  <- language
  19 fr fr pour -> pour
  19 fr fr le -> le
  19 fr fr prochain -> prochain
  19 en fr sprint -> sprint  <- language
mixed-heldout@azerty check
   0 fr fr On -> On
   0 fr fr a -> a
   0 fr fr yn -> un
   0 fr fr souci -> souci
   0 fr fr avec -> avec
   0 fr fr le -> le
   0 en fr build -> build  <- language
   0 fr fr de -> de
   0 fr fr e -> e  (meant ce)
   0 fr fr soir -> soir
   1 fr fr Je -> Je
   1 fr fr t'envoie -> t'envoie
   1 fr fr le -> le
   1 fr fr lien -> lien
   1 fr fr du -> du
   1 en fr replay -> replay  <- language
   1 fr fr apres -> après
   1 fr fr la -> la
   1 fr fr reunion -> réunion
   2 fr fr Franchement -> Franchement
   2 fr fr le -> le
   2 fr fr noubeau -> nouveau
   2 en fr design -> design  <- language
   2 fr fr est -> est
   2 fr fr vraiment -> vraiment
   2 en fr nice -> nice  <- language
   3 fr fr Tu -> Tu
   3 fr fr as -> as
   3 fr fr vu -> vu
   3 fr fr vue -> vue  (meant le)
   3 fr fr dernier -> dernier
   3 en fr update -> update  <- language
   3 fr fr de -> de
   3 en fr l'app -> l'a pp  <- language  (meant l'app)
   4 fr fr Je -> Je
   4 fr fr suis -> suis
   4 fr fr a -> à
   4 fr fr la -> la
   4 fr fr bourre -> bourre
   4 fr fr pour -> pour
   4 fr fr le -> le
   4 en fr rush -> rush  <- language
   4 fr fr de -> de
   4 fr fr fin -> fin
   4 fr fr de -> de
   4 fr fr mois -> mois
   5 fr fr Elle -> Elle
   5 fr fr bosse -> bosse
   5 fr fr en -> en
   5 en fr freelance -> freelance  <- language
   5 fr fr depuks -> depuis
   5 fr fr janvizr -> janvier
   6 fr fr On -> On
   6 fr fr se -> se
   6 fr fr cale -> cale
   6 fr fr un -> un
   6 en fr brunch -> brunch  <- language
   6 fr fr dimanche -> dimanche
   7 fr fr Il -> Il
   7 fr fr faut -> faut
   7 fr fr faire -> faire
   7 fr fr un -> un
   7 en fr backup -> backup  <- language
   7 fr fr avant -> avant
   7 fr fr de -> de
   7 fr fr tout -> tout
   7 fr fr supprumer -> supprimer
   8 fr fr J'ai -> J'ai
   8 fr fr rate -> raté
   8 fr fr le -> le
   8 fr fr train -> train
   8 fr fr mais -> mais
   8 fr fr je -> je
   8 fr fr suis -> suis
   8 en fr safe -> safe  <- language
   9 fr fr Le -> Le
   9 en fr dasjbiard -> dashboard  <- language
   9 fr fr affiche -> affiche
   9 fr fr encore -> encore
   9 fr fr les -> les
   9 fr fr anciens -> anciens
   9 fr fr chiffreq -> chiffres
  10 en fr Thanks -> Thanks  <- language
  10 en en for -> for
  10 en en the -> the
  10 en en help -> help
  10 en en with -> with
  10 en en the -> the
  10 en en report -> report
  11 fr en Pas -> Pas  <- language
  11 fr fr de -> de
  11 fr fr souci -> souci
  11 fr fr ke -> je
  11 fr fr regarde -> regarde
  11 fr fr demain -> demain
  12 en fr What -> What  <- language
  12 en en time -> time
  12 en en dors -> does
  12 en en the -> the
  12 en en party -> party
  12 en en start -> start
  12 en en tonight -> tonight
  13 fr en Vers -> Vers  <- language
  13 fr fr vingt -> vingt
  13 fr fr heures -> heures
  13 fr fr chez -> chez
  13 fr fr moi -> moi
  14 en fr Perfect -> Perfect  <- language
  14 en en don't -> don't
  14 en en forget -> forget
  14 en en the -> the
  14 en en xine -> wine
  15 fr en Super -> Super  <- language
  15 fr en apporteaussi -> apporteaussi  <- language  (meant apporte aussi)
  15 fr en du -> du  <- language
  15 fr fr fromage -> fromage
  16 en fr We -> De  <- language  (meant we)
  16 en en had -> had
  16 en en a -> a
  16 en en great -> great
  16 en en time -> time
  16 en en at -> at
  16 en en the -> the
  16 en en beach -> beach
  17 fr en Trop -> Trop  <- language
  17 fr fr bien -> bien
  17 fr fr vous -> vous
  17 fr fr avez -> avez
  17 fr fr ej -> eu
  17 fr fr du -> du
  17 fr fr soleil -> soleil
  18 en fr She -> She  <- language
  18 en fr ordered -> ordered  <- language
  18 en fr a -> a  <- language
  18 fr fr pain -> pain
  18 fr fr au -> au
  18 fr fr chocolat -> chocolat
  18 en fr with -> with  <- language
  18 en en her -> her
  18 en en coffee -> coffee
  19 fr en On -> On  <- language
  19 fr en garde -> grade  <- language  (meant garde)
  19 fr fr le -> le
  19 fr fr me -> me  (meant même)
  19 en fr workflow -> workflow  <- language
  19 fr fr pour -> pour
  19 fr fr le -> le
  19 fr fr prochain -> prochain
  19 en fr sprint -> sprint  <- language
mixed-heldout-2@azerty detect
   0 fr fr Je -> Je
   0 fr fr te -> te
   0 fr fr rappellr -> rappelle
   0 fr fr apres -> après
   0 fr fr le -> le
   0 en fr standup -> standup  <- language
   0 fr fr de -> de
   0 fr fr midi -> midi
   1 fr fr Le -> Le
   1 fr fr client -> client
   1 fr fr a -> a
   1 fr fr valide -> validé
   1 fr fr la -> la
   1 en fr roadmap -> roadmap  <- language
   1 fr fr hier -> hier
   1 fr fr soir -> soir
   2 fr fr On -> On
   2 fr fr a -> a
   2 fr fr fini -> fini
   2 fr fr les -> les
   2 fr fr yests -> tests
   2 fr fr et -> et
   2 fr fr tout -> tout
   2 fr fr est -> est
   2 en fr green -> green  <- language
   3 fr fr C -> C  (meant ça)
   3 fr fr marche -> marche
   3 fr fr je -> je
   3 en fr check -> check  <- language
   3 fr fr ca -> ça
   3 fr fr demain -> demain
   3 fr fr matin -> matin
   4 fr fr J'ai -> J'ai
   4 fr fr mis -> mis
   4 fr fr le -> le
   4 fr fr fichier -> fichier
   4 fr fr xans -> dans
   4 fr fr le -> le
   4 en fr drive -> drive  <- language
   4 fr fr pzrtage -> partage  (meant partagé)
   5 fr fr Elle -> Elle
   5 fr fr a -> a
   5 fr fr adore -> adoré
   5 fr fr le -> le
   5 fr fr concert -> concert
   5 fr fr malgee -> malgré
   5 fr fr la -> la
   5 fr fr pluie -> pluie
   6 en fr Can -> Can  <- language
   6 en fr you -> you  <- language
   6 en en send -> send
   6 en en me -> me
   6 en en the -> the
   6 en en slides -> slides
   6 en en before -> before
   6 en en lunch -> lunch
   7 en en The -> The
   7 en en meeting -> meeting
   7 en en moved -> moved
   7 en en to -> to
   7 en en thursday -> thursday
   7 en en adternoon -> afternoon
   8 en en Sorry -> Sorry
   8 en en i -> i
   8 en en was -> was
   8 en en stuck -> stuck
   8 en en in -> in
   8 en en traffic -> traffic
   8 en en this -> this
   8 en en morning -> morning
   9 en en No -> No
   9 en en worries -> worries
   9 en en see -> see
   9 en en you -> you
   9 en en at -> at
   9 en en the -> the
   9 en en office -> office
   9 fr en drmaon -> drmaon  <- language  (meant demain)
  10 fr en Merci -> Merci  <- language
  10 fr fr pour -> pour
  10 fr fr ton -> ton
  10 fr fr aide -> aide
  10 fr fr sur -> sur
  10 fr fr le -> le
  10 en fr oitch -> match  <- language  (meant pitch)
  11 fr fr Le -> Le
  11 fr fr rendu -> rendu
  11 fr fr final -> final
  11 fr fr est -> est
  11 fr fr prdvu -> prévu
  11 fr fr pour -> pour
  11 fr fr lùdi -> lui  (meant lundi)
  12 en fr We -> De  <- language  (meant we)
  12 en fr should -> should  <- language
  12 en en grab -> grab
  12 en en a -> a
  12 en en drink -> drink
  12 en en after -> after
  12 en en work -> work
  13 fr en Bonne -> Bonne  <- language
  13 fr fr idee -> idée
  13 fr fr on -> on
  13 fr fr se -> se
  13 fr fr retroube -> retrouve
  13 fr fr au -> au
  13 fr fr bar -> bar
  14 en fr Let -> Let  <- language
  14 en fr me -> me  <- language
  14 en fr lnow -> nos  <- language  (meant know)
  14 en en when -> when
  14 en en you -> you
  14 en en arz -> are
  14 en en readymerci -> readymerci  (meant ready merci)
  15 fr en Je -> Je  <- language
  15 fr en suisprey -> suisprey  <- language  (meant suis prêt)
  15 fr fr dans -> dans
  15 fr fr cinq -> cinq
  15 fr fr minuted -> minutes
  16 en fr The -> The  <- language
  16 en en new -> new
  16 en en feagure -> feature
  16 en en looks -> looks
  16 en en really -> really
  16 en en good -> good
  17 fr en Bravo -> Bravo  <- language
  17 fr en pour -> pour  <- language
  17 fr fr le -> le
  17 fr fr biulot -> boulot
  17 fr fr c'est -> c'est
  17 fr fr yop -> toi  (meant top)
  18 en en I -> I
  18 en en will -> will
  18 en en ping -> ping
  18 en en you -> you
  18 en en tomorrow -> tomorrow
  18 en en about -> about
  18 en en the -> the
  18 en en budget -> budget
  19 fr en Parfait -> Parfait  <- language
  19 fr fr je -> je
  19 fr fr regarde -> regarde
  19 fr fr le -> le
  19 fr fr budget -> budget
  19 fr fr demain -> demain
mixed-heldout-2@azerty check
   0 fr fr Je -> Je
   0 fr fr te -> te
   0 fr fr rappellr -> rappelle
   0 fr fr apres -> après
   0 fr fr le -> le
   0 en fr standup -> stand up  <- language  (meant standup)
   0 fr fr de -> de
   0 fr fr midi -> midi
   1 fr fr Le -> Le
   1 fr fr client -> client
   1 fr fr a -> a
   1 fr fr valide -> validé
   1 fr fr la -> la
   1 en fr roadmap -> road map  <- language  (meant roadmap)
   1 fr fr hier -> hier
   1 fr fr soir -> soir
   2 fr fr On -> On
   2 fr fr a -> a
   2 fr fr fini -> fini
   2 fr fr les -> les
   2 fr fr yests -> tests
   2 fr fr et -> et
   2 fr fr tout -> tout
   2 fr fr est -> est
   2 en fr green -> green  <- language
   3 fr fr C -> C  (meant ça)
   3 fr fr marche -> marche
   3 fr fr je -> je
   3 en fr check -> check  <- language
   3 fr fr ca -> ça
   3 fr fr demain -> demain
   3 fr fr matin -> matin
   4 fr fr J'ai -> J'ai
   4 fr fr mis -> mis
   4 fr fr le -> le
   4 fr fr fichier -> fichier
   4 fr fr xans -> dans
   4 fr fr le -> le
   4 en fr drive -> drive  <- language
   4 fr fr pzrtage -> partage  (meant partagé)
   5 fr fr Elle -> Elle
   5 fr fr a -> a
   5 fr fr adore -> adoré
   5 fr fr le -> le
   5 fr fr concert -> concert
   5 fr fr malgee -> malgré
   5 fr fr la -> la
   5 fr fr pluie -> pluie
   6 en fr Can -> Can  <- language
   6 en fr you -> you  <- language
   6 en en send -> send
   6 en en me -> me
   6 en en the -> the
   6 en en slides -> slides
   6 en en before -> before
   6 en en lunch -> lunch
   7 en en The -> The
   7 en en meeting -> meeting
   7 en en moved -> moved
   7 en en to -> to
   7 en en thursday -> thursday
   7 en en adternoon -> afternoon
   8 en en Sorry -> Sorry
   8 en en i -> I
   8 en en was -> was
   8 en en stuck -> stuck
   8 en en in -> in
   8 en en traffic -> traffic
   8 en en this -> this
   8 en en morning -> morning
   9 en en No -> No
   9 en en worries -> worries
   9 en en see -> see
   9 en en you -> you
   9 en en at -> at
   9 en en the -> the
   9 en en office -> office
   9 fr en drmaon -> demon  <- language  (meant demain)
  10 fr en Merci -> Merci  <- language
  10 fr fr pour -> pour
  10 fr fr ton -> ton
  10 fr fr aide -> aide
  10 fr fr sur -> sur
  10 fr fr le -> le
  10 en fr oitch -> pitch  <- language
  11 fr fr Le -> Le
  11 fr fr rendu -> rendu
  11 fr fr final -> final
  11 fr fr est -> est
  11 fr fr prdvu -> prévu
  11 fr fr pour -> pour
  11 fr fr lùdi -> lui  (meant lundi)
  12 en fr We -> De  <- language  (meant we)
  12 en fr should -> should  <- language
  12 en en grab -> grab
  12 en en a -> a
  12 en en drink -> drink
  12 en en after -> after
  12 en en work -> work
  13 fr en Bonne -> Bonne  <- language
  13 fr fr idee -> idée
  13 fr fr on -> on
  13 fr fr se -> se
  13 fr fr retroube -> retrouve
  13 fr fr au -> au
  13 fr fr bar -> bar
  14 en fr Let -> Let  <- language
  14 en fr me -> me  <- language
  14 en fr lnow -> know  <- language
  14 en en when -> when
  14 en en you -> you
  14 en en arz -> are
  14 en en readymerci -> readymerci  (meant ready merci)
  15 fr en Je -> Je  <- language
  15 fr en suisprey -> suis prêt  <- language
  15 fr fr dans -> dans
  15 fr fr cinq -> cinq
  15 fr fr minuted -> minutes
  16 en fr The -> The  <- language
  16 en en new -> new
  16 en en feagure -> feature
  16 en en looks -> looks
  16 en en really -> really
  16 en en good -> good
  17 fr en Bravo -> Bravo  <- language
  17 fr en pour -> pour  <- language
  17 fr fr le -> le
  17 fr fr biulot -> boulot
  17 fr fr c'est -> c'est
  17 fr fr yop -> toi  (meant top)
  18 en en I -> I
  18 en en will -> will
  18 en en ping -> ping
  18 en en you -> you
  18 en en tomorrow -> tomorrow
  18 en en about -> about
  18 en en the -> the
  18 en en budget -> budget
  19 fr en Parfait -> Parfait  <- language
  19 fr fr je -> je
  19 fr fr regarde -> regarde
  19 fr fr le -> le
  19 fr fr budget -> budget
  19 fr fr demain -> demain
```

</details>
