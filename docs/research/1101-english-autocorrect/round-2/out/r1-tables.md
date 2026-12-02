## Totals

| | Apple | build 47 | develop Release | develop Release, bilingual off |
|---|---:|---:|---:|---:|
| Sentences | 58 | 58 | 58 | 58 |
| **Sentences exactly right** (case ignored) | 51 | 35 | 44 | 53 |
| Words | 417 | 417 | 417 | 417 |
| Words typed wrong | 73 | 73 | 73 | 73 |
| **Typed wrong, fixed** | 68 | 54 | 63 | 68 |
| Typed wrong, missed (left as typed) | 4 | 17 | 9 | 5 |
| **Wrongly changed** (broken + miscorrected) | 3 | 9 | 7 | 0 |
| …broken (typed right, changed) | 2 | 7 | 6 | 0 |
| …miscorrected (typed wrong, changed to another wrong word) | 1 | 2 | 1 | 0 |
| …of the wrongly changed, right after a user typo | 0 | 0 | 0 | 0 |
| Wrong words in the final text | 7 | 26 | 16 | 5 |
| …of which right after a user typo (counted apart) | 0 | 2 | 2 | 1 |
| Casing: `i`, `i'm`, `i'll`... left lowercase mid-sentence (of 9) | 0 | 8 | 2 | 0 |
| Casing: names and brands written with a capital (of 22) | 14 | 1 | 6 | 6 |

## Per failure family: words right / words in the family (wrongly changed)

| family | words | Apple | build 47 | develop Release | develop Release, bilingual off |
|---|---:|---|---|---|---|
| Pierre's device journal | 4 | 4 (0) | 3 (0) | 3 (0) | 3 (0) |
| after a name or brand | 14 | 14 (0) | 14 (0) | 14 (0) | 14 (0) |
| contraction | 14 | 14 (0) | 14 (0) | 11 (0) | 14 (0) |
| contraction, real word typed | 13 | 13 (0) | 5 (0) | 10 (1) | 11 (0) |
| doubled letter | 3 | 1 (0) | 2 (0) | 3 (0) | 3 (0) |
| missed letter | 3 | 2 (0) | 1 (1) | 3 (0) | 3 (0) |
| name or brand | 22 | 21 (1) | 18 (4) | 21 (1) | 22 (0) |
| neighbour key | 12 | 12 (0) | 8 (0) | 11 (0) | 12 (0) |
| no apostrophe | 23 | 23 (0) | 15 (0) | 17 (1) | 21 (0) |
| real word that looks like a contraction | 8 | 7 (1) | 8 (0) | 8 (0) | 8 (0) |
| sentence start | 58 | 56 (1) | 51 (1) | 51 (4) | 56 (0) |
| short word with a slip | 19 | 18 (1) | 11 (0) | 14 (1) | 18 (0) |
| single letter | 18 | 18 (0) | 18 (0) | 18 (0) | 18 (0) |
| slang / shorthand | 13 | 13 (0) | 12 (1) | 10 (3) | 13 (0) |
| swapped letters | 21 | 19 (1) | 18 (1) | 19 (0) | 19 (0) |
| typo list pair | 7 | 7 (0) | 7 (0) | 7 (0) | 7 (0) |

## Sentence by sentence

Wrong words in **bold**. `typed` is what the typist pressed.

| # | expected | typed | Apple | build 47 | develop Release | develop Release, bilingual off |
|---:|---|---|---|---|---|---|
| 1 | i don't think i'm gonna make it tonight | i dont think im gonna make it tonight | ✓ | ✓ | ✓ | ✓ |
| 2 | can't wait to see you guys this weekend | cant wait to see you guys this weekend | ✓ | ✓ | ✓ | ✓ |
| 3 | you're gonna love the new taylor swift album | youre gonna love the new taylor swift album | ✓ | ✓ | ✓ | ✓ |
| 4 | i'll be there in like ten minutes | ill be there in like ten minutes | ✓ | ✓ | ✓ | ✓ |
| 5 | my grandma is ill so i'm staying home | my grandma is ill so im staying home | My grandma is **I’ll** so I’m staying home | ✓ | **M'y** grandma is ill so **im** staying home | ✓ |
| 6 | it's raining so we're taking an uber | its raining so were taking an uber | ✓ | It's raining so **were** taking an uber | It's raining so **were** taking an uber | It's raining so **were** taking an uber |
| 7 | the dog hurt its paw at the park | the dog hurt its paw at the parl | ✓ | ✓ | ✓ | ✓ |
| 8 | we were at chipotle when you called | we were at chipotle whne you called | ✓ | ✓ | We were at **chiotte** when you called | ✓ |
| 9 | lol that was the funniest thing ever | lol that was the funniest thign ever | ✓ | ✓ | ✓ | ✓ |
| 10 | tbh i didn't even like the movie | tbh i didnt even like the moive | ✓ | ✓ | **Tu** I didn't even like the movie | ✓ |
| 11 | can you venmo me for the pizza | can you venmo me for the pizza | ✓ | Can you **venom** me for the pizza | ✓ | ✓ |
| 12 | she said she would text me back | she siad she would text me back | ✓ | ✓ | ✓ | ✓ |
| 13 | i have to go to target after work | i hvae to go ro target after work | ✓ | I have to go **ro** target after work | ✓ | ✓ |
| 14 | what time does the game start tomorrow | what time does the game strat tommorow | What time does the game **strat** tomorrow | What time does the game **strat** tomorrow | What time does the game **strat** tomorrow | What time does the game **strat** tomorrow |
| 15 | i really appreciate it thank you so much | i realy appreciate it thank you so much | ✓ | ✓ | ✓ | ✓ |
| 16 | that's definitely the best pizza in town | thats definitly the best pizza in town | ✓ | ✓ | ✓ | ✓ |
| 17 | my coworker jaxon said the meeting got moved | my coworker jaxon said the meetign got moved | ✓ | My **coworkers** **jax** **on** said the meeting got moved | ✓ | ✓ |
| 18 | kayla is coming over later with her sister | kayla is comming over later with her sister | ✓ | ✓ | ✓ | ✓ |
| 19 | did you see what brandon posted on instagram | did you see what brandon posted on instagram | ✓ | ✓ | ✓ | ✓ |
| 20 | ok i'll call you when i get home | ok ill call you when i get hime | ✓ | ✓ | Ok **il** call you when I get home | ✓ |
| 21 | are u still at the gym | are u still at the gym | ✓ | ✓ | ✓ | ✓ |
| 22 | i'm so tired i could sleep for days | im so tirwd i could sleep for days | ✓ | ✓ | ✓ | ✓ |
| 23 | we should get coffee at starbucks before class | we shoudl get coffee at starbucks before class | ✓ | ✓ | ✓ | ✓ |
| 24 | he's not answering his phone again | hes not answering his phonr again | ✓ | ✓ | ✓ | ✓ |
| 25 | is it ok if i bring my friend | is it ok if i brign my freind | ✓ | ✓ | ✓ | ✓ |
| 26 | that's so weird i never got the email | thats so wierd i never got the email | ✓ | ✓ | ✓ | ✓ |
| 27 | let's grab lunch at noon tomorrow | lets grab lunch at noon tomorrow | ✓ | **Lets** grab lunch at noon tomorrow | ✓ | ✓ |
| 28 | he lets his kids stay up late | he lets his kids stay up late | ✓ | ✓ | ✓ | ✓ |
| 29 | i won't be able to make it sorry | i wont be able to make it sorry | ✓ | I **wont** be able to make it sorry | ✓ | ✓ |
| 30 | i'd love to come but i have work | id love to come but i have work | ✓ | **Id** love to come but i have work | ✓ | ✓ |
| 31 | we'll see how it goes next week | well see how it goes next week | ✓ | **Well** see how it goes next week | ✓ | ✓ |
| 32 | well that went better than expected | well that went better than expectd | ✓ | Well that went better than **expects** | ✓ | ✓ |
| 33 | omg did you hear about the new iphone | omg did you hear about the new iphpne | ✓ | ✓ | ✓ | ✓ |
| 34 | idk what he wants for his birthday | idk what he wnats for his birthday | ✓ | **Idl** what he **whats** for his birthday | **Ici** what he wants for his birthday | ✓ |
| 35 | a lot of people were there last night | a lot of peopel were there last nigth | ✓ | ✓ | ✓ | ✓ |
| 36 | i was gonna say the same thing | i was gonna say hte same thing | ✓ | ✓ | ✓ | ✓ |
| 37 | can you send me the address again | can yoi send me the address again | ✓ | ✓ | ✓ | ✓ |
| 38 | my mom wants us to come for thanksgiving | my mon wants us to come for thanksgiving | ✓ | My **mon** wants us to come for thanksgiving | My **mon** wants us to come for thanksgiving | ✓ |
| 39 | the package from amazon should arrive friday | the pacakge from amazon should arrive friday | ✓ | ✓ | ✓ | ✓ |
| 40 | ngl that test was really hard | ngl that test was reallly hard | Ngl that test was **reallly** hard | ✓ | **Nul** that test was really hard | ✓ |
| 41 | where are you guys sitting | wher are you guys sitting | **Wher** are you guys sitting | **Wher** are you guys sitting | ✓ | ✓ |
| 42 | just got out of the shower be right there | just got out of the shoqer be right there | ✓ | ✓ | ✓ | ✓ |
| 43 | i think it's in the top drawer | i think its in the top drawer | ✓ | I think **its** in the top drawer | ✓ | ✓ |
| 44 | is netflix down for you too | is netflix down for yuo too | ✓ | ✓ | ✓ | ✓ |
| 45 | sounds good see you at six | sounds good see you st six | ✓ | Sounds good see you **st** six | ✓ | ✓ |
| 46 | they're already at the restaurant waiting | theyre already at the restaurant waiting | ✓ | ✓ | ✓ | ✓ |
| 47 | i just can't believe it's already december | i just cant belive its already december | ✓ | I just can't believe **its** already december | ✓ | ✓ |
| 48 | my brother mike is in town this week | my brother mike is jn town thsi week | ✓ | My brother mike is **jn** town this week | ✓ | ✓ |
| 49 | do you want to watch something on hulu | do you want to watch somethign on hulu | ✓ | Do you want to watch something on **july** | ✓ | ✓ |
| 50 | thanks for the ride last night | thansk for the ride last night | ✓ | ✓ | ✓ | ✓ |
| 51 | k see you there in a bit | k see you there in a bit | ✓ | ✓ | ✓ | ✓ |
| 52 | i didn't know you were coming too | i didnt know you were cominf too | ✓ | ✓ | ✓ | ✓ |
| 53 | the food at that place was so good | the food at that place was so goood | The food at that place was so **goood** | The food at that place was so **goood** | ✓ | ✓ |
| 54 | ur sister just texted me | ur sister just texted me | ✓ | Ur sister just **tested** me | Ur sister just **textes** me | ✓ |
| 55 | why are you up so early | hwy are you up so early | **Hey** are you up so early | **Hwy** are you up so early | **Hwy** are you up so early | **Hwy** are you up so early |
| 56 | we're going to coachella with priya and dev | were going to coachella with priya and dev | We’re going to Coachella with **Oriya** and dev | **Were** going to coachella with **prima** and dev | **Were** going to Coachella with Priya and dev | **Were** going to Coachella with Priya and dev |
| 57 | i'm afraid that you're correct on this | im afraid thzg youre correct on tgis | ✓ | ✓ | **Im** afraid that **youre** correct on this | ✓ |
| 58 | hope you're doing well my friend | hope youre doidn well my ftiend | ✓ | Hope you're **doidn** well my friend | Hope you're **doidn** well my friend | Hope you're **doidn** well my friend |

✓: the whole sentence is right, case ignored.

## Every word a keyboard got wrong

| keyboard | # | outcome | meant | typed | wrote | after a user typo | families |
|---|---:|---|---|---|---|---|---|
| Apple | 5 | broken | ill | ill | I’ll |  | real word that looks like a contraction |
| Apple | 14 | missed | start | strat | strat |  | swapped letters |
| Apple | 40 | missed | really | reallly | reallly |  | doubled letter |
| Apple | 41 | missed | where | wher | Wher |  | missed letter, sentence start |
| Apple | 53 | missed | good | goood | goood |  | doubled letter |
| Apple | 55 | miscorrected | why | hwy | Hey |  | swapped letters, short word with a slip, sentence start |
| Apple | 56 | broken | priya | priya | Oriya |  | name or brand |
| build 47 | 6 | missed | we're | were | were |  | contraction, real word typed, no apostrophe |
| build 47 | 11 | broken | venmo | venmo | venom |  | name or brand |
| build 47 | 13 | missed | to | ro | ro |  | neighbour key, short word with a slip |
| build 47 | 14 | missed | start | strat | strat |  | swapped letters |
| build 47 | 17 | broken | coworker | coworker | (joined/split) |  |  |
| build 47 | 17 | broken | jaxon | jaxon | (joined/split) |  | name or brand |
| build 47 | 27 | missed | let's | lets | Lets |  | contraction, real word typed, no apostrophe, sentence start |
| build 47 | 29 | missed | won't | wont | wont |  | contraction, real word typed, no apostrophe |
| build 47 | 30 | missed | i'd | id | Id |  | contraction, real word typed, no apostrophe, short word with a slip, sentence start |
| build 47 | 31 | missed | we'll | well | Well |  | contraction, real word typed, no apostrophe, sentence start |
| build 47 | 32 | miscorrected | expected | expectd | expects |  | missed letter |
| build 47 | 34 | broken | idk | idk | Idl |  | slang / shorthand, sentence start |
| build 47 | 34 | miscorrected | wants | wnats | whats |  | swapped letters |
| build 47 | 38 | missed | mom | mon | mon |  | neighbour key, short word with a slip |
| build 47 | 41 | missed | where | wher | Wher |  | missed letter, sentence start |
| build 47 | 43 | missed | it's | its | its |  | contraction, real word typed, no apostrophe, short word with a slip |
| build 47 | 45 | missed | at | st | st |  | neighbour key, short word with a slip |
| build 47 | 47 | missed | it's | its | its | yes | contraction, real word typed, no apostrophe, short word with a slip |
| build 47 | 48 | missed | in | jn | jn |  | neighbour key, short word with a slip |
| build 47 | 49 | broken | hulu | hulu | july |  | name or brand |
| build 47 | 53 | missed | good | goood | goood |  | doubled letter |
| build 47 | 54 | broken | texted | texted | tested |  |  |
| build 47 | 55 | missed | why | hwy | Hwy |  | swapped letters, short word with a slip, sentence start |
| build 47 | 56 | missed | we're | were | Were |  | contraction, real word typed, no apostrophe, sentence start |
| build 47 | 56 | broken | priya | priya | prima |  | name or brand |
| build 47 | 58 | missed | doing | doidn | doidn | yes | Pierre's device journal |
| develop Release | 5 | broken | my | my | M'y |  | sentence start |
| develop Release | 5 | missed | i'm | im | im |  | contraction, no apostrophe, short word with a slip |
| develop Release | 6 | missed | we're | were | were |  | contraction, real word typed, no apostrophe |
| develop Release | 8 | broken | chipotle | chipotle | chiotte |  | name or brand |
| develop Release | 10 | broken | tbh | tbh | Tu |  | slang / shorthand, sentence start |
| develop Release | 14 | missed | start | strat | strat |  | swapped letters |
| develop Release | 20 | miscorrected | i'll | ill | il |  | contraction, real word typed, no apostrophe, short word with a slip |
| develop Release | 34 | broken | idk | idk | Ici |  | slang / shorthand, sentence start |
| develop Release | 38 | missed | mom | mon | mon |  | neighbour key, short word with a slip |
| develop Release | 40 | broken | ngl | ngl | Nul |  | slang / shorthand, sentence start |
| develop Release | 54 | broken | texted | texted | textes |  |  |
| develop Release | 55 | missed | why | hwy | Hwy |  | swapped letters, short word with a slip, sentence start |
| develop Release | 56 | missed | we're | were | Were |  | contraction, real word typed, no apostrophe, sentence start |
| develop Release | 57 | missed | i'm | im | Im |  | contraction, no apostrophe, short word with a slip, sentence start |
| develop Release | 57 | missed | you're | youre | youre | yes | contraction, no apostrophe |
| develop Release | 58 | missed | doing | doidn | doidn | yes | Pierre's device journal |
| develop Release, bilingual off | 6 | missed | we're | were | were |  | contraction, real word typed, no apostrophe |
| develop Release, bilingual off | 14 | missed | start | strat | strat |  | swapped letters |
| develop Release, bilingual off | 55 | missed | why | hwy | Hwy |  | swapped letters, short word with a slip, sentence start |
| develop Release, bilingual off | 56 | missed | we're | were | Were |  | contraction, real word typed, no apostrophe, sentence start |
| develop Release, bilingual off | 58 | missed | doing | doidn | doidn | yes | Pierre's device journal |
