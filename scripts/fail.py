import gzip,hashlib,os,sys,subprocess,time
S=sys.argv[1]; good=gzip.compress(b"hello\t2005,3,1\t1990,9,9\n"*1000); h=hashlib.sha256(good).hexdigest()
names=[f"1-{i:05d}-of-00004.gz" for i in range(4)]; bad=names[2]
for case in ("wrong-hash","truncated","garbage","missing","ok"):
    T=f"{S}/fail/{case}"
    for d in ("scripts","books/eng","work"): os.makedirs(f"{T}/{d}",exist_ok=True)
    for n in names:
        if case=="missing" and n==bad: continue
        data=good
        if n==bad and case=="truncated": data=good[:40]
        if n==bad and case=="garbage": data=b"<html>error</html>"
        open(f"{T}/books/eng/{n}","wb").write(data)
    s=open("scripts/curate_en_dictionary.py").read()
    s=s.replace('"https://storage.googleapis.com/books/ngrams/books/20200217"',f'"file://{T}/books"').replace('{"eng": 24, "eng-fiction": 1}','{"eng": 4}')
    s=s[:s.index("    sure, known = scowl(work)\n    words")]+'    print("shares", dict(book_shares(work)))\n\n\n'+s[s.index('if __name__'):]
    open(f"{T}/scripts/curate_en_dictionary.py","w").write(s)
    open(f"{T}/scripts/en_dictionary_inputs.sha256","w").write("".join(f"{'0'*64 if case=='wrong-hash' and n==bad else h}  eng/{n}\n" for n in names))
    os.makedirs(f"{T}/tools/misspellings",exist_ok=True); open(f"{T}/tools/misspellings/removed-en.tsv","w").write("misspelling\ttarget\n")
    t=time.time(); r=subprocess.run([sys.executable,f"{T}/scripts/curate_en_dictionary.py",f"{T}/work"],capture_output=True,text=True,timeout=60)
    print(f"== {case}: exit {r.returncode} in {time.time()-t:.1f} s, cached {len(os.listdir(T+'/work'))} of 4"); print("  ",r.stderr.strip()[-300:] or r.stdout.strip()[-60:])
