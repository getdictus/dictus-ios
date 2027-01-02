"""plan_coincee.py <out> <dictus|apple> [trials]: the stuck letter. Pairs whose 2nd key sits just above the 1st, 2nd finger 80 or 150 ms
after the 1st, each down 45 ms. Read, then a far « o » (next touch), then read again: pending / lost / doubled."""
import sys
out,kb=sys.argv[1:3]; n=int(sys.argv[3]) if len(sys.argv)>3 else 20; dy=6.7 if kb=="apple" else 0
K={"d":(103,666.3),"e":(103,612.3),"f":(143,666.3),"r":(143,612.3),"j":(261,666.3),"u":(261,612.3),"n":(280,720.8)}
with open(out,"w") as f:
    f.write("warm\tcmd:show wait:2500 cmd:read wait:200\n")
    for i in range(n):
        for p in("de","fr","ju","nj"):
            for d in(80,150):
                a,b=K[p[0]],K[p[1]]
                f.write(f"{p}-{d}#{i}\tcmd:empty wait:400 touch:{a[0]},{a[1]+dy:.1f},0,45;{b[0]},{b[1]+dy:.1f},{d},{d+45} wait:400 cmd:read wait:40 touch:339.5,{612.3+dy:.1f},0,45 wait:250 cmd:read wait:60\n")
