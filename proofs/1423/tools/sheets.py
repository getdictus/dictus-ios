"""Before | after sheets: the keyboard while held, and the field once lifted."""
import subprocess, os
C="caps"; W={"mini":(744,1133),"11":(820,1180),"13":(1032,1376)}
ROWS={"portrait":[("fr-e","fr · e held"),("fr-e-slide","fr · e slid"),("fr-e-tap","fr · e tapped"),("fr-shift-e","fr · E held"),("fr-y","fr · y held"),("fr-a","fr · a held"),("de-s","de · s held"),("es-n","es · n held"),("de-qwerty-a","de QWERTY · a held"),("de-qwerty-s","de QWERTY · s held"),("en-a","en · a held"),("en-a-slide","en · a slid")],
"landscape":[("fr-side-e","fr · e held"),("fr-side-e-slide","fr · e slid"),("fr-side-e-tap","fr · e tapped"),("de-side-s","de · s held"),("es-side-n","es · n held")]}
def run(*a): subprocess.run(a,check=True)
for s,(w,h) in W.items():
    for o,rows in ROWS.items():
        pw=w if o=="portrait" else h; ph=h if o=="portrait" else w; out=[]
        for k,label in rows:
            cells=[]
            for t in("before","after"):
                held=f"{C}/{t}/{s}-{k}.png"; lift=f"{C}/{t}/{s}-{k}-lifted.png"; f=f"tmp-{t}.png"
                field=["(",lift,"-resize",f"{pw}x","-gravity","north","-crop",f"{pw}x95+0+32","+repage",")"]
                kb=["(",held,"-resize",f"{pw}x","-gravity","south","-crop",f"{pw}x{int(ph*(.37 if o=='portrait' else .70))}+0+0","+repage",")"] if os.path.exists(held) else []
                run("magick",*kb,*field,"-append","-bordercolor","#888","-border","1","-gravity","north","-background","#0A1628","-fill","white","-splice","0x34","-pointsize","22","-annotate","+0+4",f"{t.upper()} — {label}",f); cells.append(f)
            r=f"tmp-{len(out)}.png"; run("magick",*cells,"+append",r); out.append(r)
        run("magick",*out,"-append","-resize","1500x","-strip","-colors","128",f"proof/sheets/{s}-{o}.png")
        for f in out+["tmp-before.png","tmp-after.png"]: os.remove(f)
