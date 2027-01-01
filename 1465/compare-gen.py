import itertools,random
random.seed(1)
out=[]
def add(l,t): out.append(l+"\t"+t)
# systematic: prefix × number × gap × ordinal/other × follower
en_n="one two nine ten twelve fifteen nineteen twenty thirty ninety twenty-three|twenty three|one hundred|two hundred|one hundred twenty|one hundred and twenty|two thousand|twenty thousand|three million|nineteen hundred|twenty twenty|nineteen eighty|two thirty|three fifteen|zero|hundred|thousand|million|billion".replace(" ten"," ten")
en_n=[x for part in [en_n.split("|")[0].split(" ")] for x in part]+en_n.split("|")[1:]
en_o="first second third fourth fifth ninth tenth eleventh twelfth fifteenth twentieth thirtieth fortieth hundredth thousandth millionth seconds thirds firsts hundredths and first|and second|and third|and twentieth"
en_o=en_o.split("|")[0].split(" ")[:-2]+["and first"]+en_o.split("|")[1:]
en_f=["","-class tickets"," class tickets","-party apps"," people"," of May"," percent"," dollars"," place",", then"," and five"," twenty"," 5"," one"," half"," time"]
en_p=["","the ","at ","from ","on ","in ","page ","on May ","May ","for May ","about "]
for p,n,g,o,f in itertools.product(en_p,en_n,[" ","-"],en_o,en_f): add("en",p+n+g+o+f)
fr_n=["un","deux","neuf","dix","onze","seize","dix-sept","vingt","trente","soixante","soixante-dix","quatre-vingt","quatre-vingts","quatre-vingt-dix","nonante","septante","vingt-trois","vingt trois","cent","deux cents","deux cent","cent vingt","mille","deux mille","vingt mille","million","millions","un million","trois millions","milliards","deux milliards","zéro","trois virgule cinq"]
fr_o=["premier","premiers","première","premières","second","seconde","secondes","unième","deuxième","deuxièmes","troisième","cinquième","cinquièmes","neuvième","dixième","dixièmes","onzième","seizième","vingtième","vingtièmes","centième","centièmes","millième","millièmes","millionième","et un","et une","et unième","et onze","et onzième","et deuxième","tiers","quarts"]
fr_f=[""," fois"," places","-classe"," pour cent"," euros"," de seconde"," mai",", puis"," et demi"," vingt"," 5"," heures"," mille"]
fr_p=["","la ","les ","des ","le ","à ","page ","il y a ","quelques "]
for p,n,g,o,f in itertools.product(fr_p,fr_n,[" ","-"],fr_o,fr_f): add("fr",p+n+g+o+f)
# pairs of numbers then a hyphenated or plain word
for p,a,b,g,w in itertools.product(["","at ","from ","in ","May five "],["two","three","nineteen","twenty","twelve"],["ten","fifteen","thirty","twenty-six","eighty-four","thirty five","fifty","one"],[" ","-",", "],["page reports","dollar bills","style","ish","PM","a.m.","minute","","first","second","20","and five","ten","Alice"]): add("en",p+a+" "+b+g+w)
for p,d,f in itertools.product(["","on ","for ","through ","by ","in ","of ","since ","As of ","starting ","this ","next ","early ","late ","mid ","mid-","between ","and ","the ","is ","or ","and on ","Monday, ","Monday ","until ","during ","past ","till ","about ","than ","Thanks. ","Really? ","Yes, ","He said: ","as of ","the week of ","through to ","(",chr(34),"and if ","at 9 a.m., ","for the "],["May one","may one","May One","June one","May two","May first","May-one"],[""," ask why?"," at noon",", 2026"," twenty twenty-six"," 2026"," or two"," to May five"," through May five"," and May two"," is a holiday"," twenty people"," hundred","."," is"," was off"," will do"," until June"," till June"," or June one","-off",": go","?"," of us"," 5"," first"," people"," should"," 2026 to May two",", twenty twenty-six"," PM"]): add("en",p+d+f)
W={"en":"zero one two seven ten nineteen twenty thirty hundred thousand million and point percent first second third fiftieth at pm May for of 5 2026 class party Alice December euros the in from to dollars".split(),
"fr":"zéro un deux quatre dix onze vingt soixante nonante quatre-vingts cent mille million millions milliards et virgule heures pour 5 2026 premier unième deuxième dixième centième fois Alice décembre euros la des les PR".split()}
for l in W:
  for _ in range(60000):
    k=random.randint(3,9); add(l,"".join(random.choice(W[l])+random.choice([" "," "," "," "," ","-",", "]) for _ in range(k)).rstrip(" ,-"))
print("\n".join(dict.fromkeys(out)))
