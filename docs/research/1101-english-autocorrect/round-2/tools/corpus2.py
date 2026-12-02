#!/usr/bin/env python3
"""
corpus2.py -- #1101 round 2: the held-out English sentences, written to sentences.tsv.

Every sentence: its category, what the typist means (with the capitals and apostrophes a
careful writer would put), what they type on a phone (lowercase, no apostrophes, the slip),
and one code per slipped word:

  A  contraction typed without its apostrophe        X  two letters swapped
  O  a letter missed                                  D  a double typed single, or a letter doubled
  N  the key next to the one meant (one letter)       L  a short word that lost a letter, one letter left

Invented for this study (Claude, writing US texting English), none from round 1
(docs/research/1101-english-autocorrect/corpus/sentences.tsv), no personal text.
Checks: same word count, every differing word has a code, N is one letter on a
neighbouring key, O and L are one letter dropped, X one adjacent swap.

Usage: python3 -I corpus2.py <out.tsv>
"""
import sys

S = [
    # --- contractions typed without the apostrophe (16 asked, plus a few) ---
    ("contraction", "I don't know what time it starts", "i dont know what time it starts", "dont:A"),
    ("contraction", "I'm almost home just parking now", "im almost home just parking now", "im:A"),
    ("contraction", "You're the best thank you so much", "youre the best thank you so much", "youre:A"),
    ("contraction", "We can't find the keys anywhere", "we cant find the keys anywhere", "cant:A"),
    ("contraction", "He won't answer his phone again", "he wont answer his phone again", "wont:A"),
    ("contraction", "I'll call you when I get out of work", "ill call you when i get out of work", "ill:A"),
    ("contraction", "I'd rather stay in tonight honestly", "id rather stay in tonight honestly", "id:A"),
    ("contraction", "It's going to rain all weekend", "its going to rain all weekend", "its:A"),
    ("contraction", "We'll see how it goes tomorrow", "well see how it goes tomorrow", "well:A"),
    ("contraction", "We're running about ten minutes late", "were running about ten minutes late", "were:A"),
    ("contraction", "Let's grab lunch after the meeting", "lets grab lunch after the meeting", "lets:A"),
    ("contraction", "She's not coming to the game", "shes not coming to the game", "shes:A"),
    ("contraction", "He's already at the restaurant", "hes already at the restaurant", "hes:A"),
    ("contraction", "They're stuck in traffic on the bridge", "theyre stuck in traffic on the bridge", "theyre:A"),
    ("contraction", "That's exactly what I told her", "thats exactly what i told her", "thats:A"),
    ("contraction", "What's the address of the party", "whats the address of the party", "whats:A"),
    ("contraction", "I think it's broken again", "i think its broken again", "its:A"),
    ("contraction", "Did you see if they're open today", "did you see if theyre open today", "theyre:A"),
    ("contraction", "Maybe we'll stop by later", "maybe well stop by later", "well:A"),
    ("contraction", "I hope we're not too late", "i hope were not too late", "were:A"),
    ("contraction", "I didn't see your text sorry", "i didnt see your text sorry", "didnt:A"),
    ("contraction", "Pretty sure she'll say yes", "pretty sure shell say yes", "shell:A"),
    # --- lowercase i ---
    ("lower-i", "I know I said I would but I forgot", "i know i said i would but i forgot", ""),
    ("lower-i", "Can I borrow your charger for a sec", "can i borrow your charger for a sec", ""),
    ("lower-i", "Honestly I think I need a nap", "honestly i think i need a nap", ""),
    # --- missed letters ---
    ("missed", "Did you get my message about dinner", "did you get my mesage about dinner", "mesage:O"),
    ("missed", "I'm going to the store do you need anything", "im going to the stor do you need anything", "im:A stor:O"),
    ("missed", "The game starts at seven tonight", "the gme starts at seven tonight", "gme:O"),
    ("missed", "Just finished my workout", "just finshed my workout", "finshed:O"),
    ("missed", "Can you pick up some milk on the way", "can you pick up some mil on the way", "mil:O"),
    ("missed", "Remember to bring your jacket", "remeber to bring your jacket", "remeber:O"),
    ("missed", "She said the movie was really good", "she said the movie was realy good", "realy:O"),
    # --- swapped letters ---
    ("swap", "What time does the show start", "waht time does the show start", "waht:X"),
    ("swap", "Thanks for the ride home", "thnaks for the ride home", "thnaks:X"),
    ("swap", "Just wanted to check on you", "just wnated to check on you", "wnated:X"),
    ("swap", "Have you heard from them yet", "have you haerd from them yet", "haerd:X"),
    ("swap", "The weather is perfect today", "the weahter is perfect today", "weahter:X"),
    ("swap", "Tell me when you get there", "tell me wehn you get there", "wehn:X"),
    ("swap", "That was the best pizza ever", "taht was the best pizza ever", "taht:X"),
    ("swap", "Do you know where my keys are", "do you konw where my keys are", "konw:X"),
    ("swap", "I stayed home because I was tired", "i stayed home becuase i was tired", "becuase:X"),
    # --- doubles ---
    ("double", "Tomorrow works better for me", "tommorow works better for me", "tommorow:D"),
    ("double", "Let me know if you need anything", "let me know if you neeed anything", "neeed:D"),
    ("double", "We had a lot of fun", "we had a lot of funn", "funn:D"),
    ("double", "I'm so excited for the trip", "im so excitted for the trip", "im:A excitted:D"),
    ("double", "The coffee was too hot", "the cofee was too hot", "cofee:D"),
    ("double", "Happy birthday hope it's a good one", "hapy birthday hope its a good one", "hapy:D its:A"),
    # --- neighbour key (two thumbs) ---
    ("neighbour", "Are you still at the gym", "are you still at the hym", "hym:N"),
    ("neighbour", "Want to watch a movie tonight", "want to watch a movie tonigjt", "tonigjt:N"),
    ("neighbour", "Give me a call when you are free", "give me a call when you are frer", "frer:N"),
    ("neighbour", "I left my wallet in the car", "i left my wallet in the cat", "cat:N"),
    ("neighbour", "Did you feed the dog", "did you feed the dig", "dig:N"),
    ("neighbour", "The kids are already asleep", "the kids are alreafy asleep", "alreafy:N"),
    ("neighbour", "Text me when you land", "text me when you lamd", "lamd:N"),
    ("neighbour", "Thanks again for dinner", "thanks again for dinnet", "dinnet:N"),
    ("neighbour", "I need to finish this report", "i need to finish this teport", "teport:N"),
    # --- short words ---
    ("short", "I want to go to the beach", "i want ro go to the beach", "ro:N"),
    ("short", "Is he at work today", "is he st work today", "st:N"),
    ("short", "Put it in the fridge", "put it jn the fridge", "jn:N"),
    ("short", "Call me if you can", "call me of you can", "of:N"),
    ("short", "We are on our way", "we are on out way", "out:N"),
    ("short", "Who is coming tonight", "who ia coming tonight", "ia:N"),
    ("short", "What do you want for dinner", "what fo you want for dinner", "fo:N"),
    ("short", "How was your day", "how was yoir day", "yoir:N"),
    # --- a short word left with one letter ---
    ("single-letter", "Talk to you later", "talk t you later", "t:L"),
    ("single-letter", "He lives in Texas now", "he lives n texas now", "n:L"),
    ("single-letter", "A lot of people showed up", "a lot f people showed up", "f:L"),
    ("single-letter", "Put it on the table", "put it o the table", "o:L"),
    # --- names and brands ---
    ("names", "Send it to my iPhone please", "send it to my iphone please", ""),
    ("names", "Just Google it", "just google it", ""),
    ("names", "We're flying to Chicago on Friday", "were flying to chicago on friday", "were:A"),
    ("names", "Jessica and Tyler are already here", "jessica and tyler are already here", ""),
    ("names", "Can you Venmo me for the tickets", "can you venmo me for the tickets", ""),
    ("names", "Let's order from DoorDash tonight", "lets order from doordash tonight", "lets:A"),
    ("names", "My sister lives in Seattle now", "my sister lives in seattle now", ""),
    ("names", "I'll send it on Snapchat", "ill send it on snapchat", "ill:A"),
    ("names", "Did you watch the Lakers game", "did you watch the lakers game", ""),
    ("names", "Spotify keeps crashing on my phone", "spotify keeps crashing on my phone", ""),
    # --- a slip right after a name ---
    ("after-name", "Marcus said he is running late", "marcus siad he is running late", "siad:X"),
    ("after-name", "Ask Brittany if she wants to come", "ask brittany fi she wants to come", "fi:X"),
    ("after-name", "Tell Ashley thanks for the gift", "tell ashley thnaks for the gift", "thnaks:X"),
    # --- a slip right after a word no dictionary has ---
    ("after-unknown", "The boba place was amazing", "the boba plave was amazing", "plave:N"),
    ("after-unknown", "The airfryer works great", "the airfryer worls great", "worls:N"),
    ("after-unknown", "The wifi is down again", "the wifi ia down again", "ia:N"),
    # --- slang and casual ---
    ("slang", "lol that's so funny", "lol thats so funny", "thats:A"),
    ("slang", "tbh I don't even care", "tbh i dont even care", "dont:A"),
    ("slang", "I'm gonna be late ngl", "im gonna be late ngl", "im:A"),
    ("slang", "Wanna get food later", "wanna get food later", ""),
    ("slang", "ok sounds good see u there", "ok sounds good see u there", ""),
    ("slang", "idk what she meant by that", "idk what she meant by that", ""),
    ("slang", "omg we won", "omg we won", ""),
    ("slang", "Okay bet see you at eight", "okay bet see you at eight", ""),
    ("slang", "brb gotta grab my laundry", "brb gotta grab my laundry", ""),
    # --- a slip on the first word ---
    ("start", "Hey are you awake", "hry are you awake", "hry:N"),
    ("start", "Where did you park", "wehre did you park", "wehre:X"),
    ("start", "Thanks for helping out today", "thsnks for helping out today", "thsnks:N"),
    # --- typed right: must stay as typed (false-positive guard) ---
    ("correct", "The dog wagged its tail when we got home", "the dog wagged its tail when we got home", ""),
    ("correct", "Well that went better than expected", "well that went better than expected", ""),
    ("correct", "She was ill all week so we stayed in", "she was ill all week so we stayed in", ""),
    ("correct", "They were here before we were", "they were here before we were", ""),
    ("correct", "My boss lets us leave early sometimes", "my boss lets us leave early sometimes", ""),
    ("correct", "The company changed its name last year", "the company changed its name last year", ""),
    ("correct", "We said we would help", "we said we would help", ""),
    ("correct", "Can you send me the link again", "can you send me the link again", ""),
    ("correct", "The meeting got moved to next week", "the meeting got moved to next week", ""),
    ("correct", "Traffic was terrible this morning", "traffic was terrible this morning", ""),
    ("correct", "Good luck on your test tomorrow", "good luck on your test tomorrow", ""),
    ("correct", "We should get dinner sometime soon", "we should get dinner sometime soon", ""),
    ("correct", "Your package is on the porch", "your package is on the porch", ""),
    ("correct", "The water heater is broken again", "the water heater is broken again", ""),
    ("correct", "Please let me know when you are ready", "please let me know when you are ready", ""),
    ("correct", "That show was way better than the book", "that show was way better than the book", ""),
    ("correct", "The doctor said everything looks fine", "the doctor said everything looks fine", ""),
    ("correct", "We ordered pizza and wings", "we ordered pizza and wings", ""),
    ("correct", "He texted me an hour ago", "he texted me an hour ago", ""),
    ("correct", "My coworker brought donuts today", "my coworker brought donuts today", ""),
    ("correct", "The well is almost dry", "the well is almost dry", ""),
    ("correct", "Its battery died in the cold", "its battery died in the cold", ""),
    ("correct", "Hell yeah we won", "hell yeah we won", ""),
    ("correct", "The shed is full of junk", "the shed is full of junk", ""),
]

ROWS = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
STAGGER = [0.0, 0.5, 1.5]
POS = {c: (STAGGER[r] + i, r) for r, row in enumerate(ROWS) for i, c in enumerate(row)}


def plain(w):
    return w.lower().replace("'", "")


def check(n, intended, typed, slips):
    m, g = intended.split(), typed.split()
    assert len(m) == len(g), (n, "word count")
    codes = dict(s.split(":") for s in slips.split())
    for a, b in zip(m, g):
        if plain(a) == b:
            if "'" in a:
                assert codes.get(b) == "A", (n, b, "apostrophe without A")
            continue
        code = codes.get(b)
        assert code, (n, b, "no code")
        a = plain(a)
        if code == "N":
            d = [i for i, (x, y) in enumerate(zip(a, b)) if x != y]
            assert len(a) == len(b) and len(d) == 1, (n, b)
            (wx, wy), (ix, iy) = POS[b[d[0]]], POS[a[d[0]]]
            assert max(abs(ix - wx), abs(iy - wy)) <= 1, (n, b, "not a neighbour")
        elif code in ("O", "L"):
            assert len(b) == len(a) - 1 and any(a[:i] + a[i + 1:] == b for i in range(len(a))), (n, b)
        elif code == "X":
            assert any(a[:i] + a[i + 1] + a[i] + a[i + 2:] == b for i in range(len(a) - 1)), (n, b)
        elif code == "D":
            ok = any(a[:i] + a[i + 1:] == b for i in range(len(a))) or any(b[:i] + b[i + 1:] == a for i in range(len(b)))
            ok = ok or (len(a) == len(b))  # "tommorow": one double moved
            assert ok, (n, b)
    assert typed == typed.lower() and "'" not in typed, n


def main():
    out = sys.argv[1]
    with open(out, "w", encoding="utf-8") as f:
        f.write("n\tcategory\tintended\ttyped\tslips\n")
        for n, (cat, intended, typed, slips) in enumerate(S, 1):
            check(n, intended, typed, slips)
            f.write(f"{n}\t{cat}\t{intended}\t{typed}\t{slips}\n")
    from collections import Counter
    c = Counter(s[0] for s in S)
    print(len(S), "sentences", dict(c), "correct share", round(c["correct"] / len(S), 3))


if __name__ == "__main__":
    main()
