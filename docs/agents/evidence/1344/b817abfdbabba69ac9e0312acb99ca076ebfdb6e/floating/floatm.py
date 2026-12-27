"""floatm.py <dir> : floating iPad keyboard (iPad Air 11", @2x). Pills by their fill, rings by their
colour, each ring edge on its own; panel by its own grey against the page."""
import subprocess,sys
D=sys.argv[1]; S=2
def load(f):
    w,h=map(int,subprocess.check_output(['magick','identify','-format','%w %h',f]).split())
    b=subprocess.check_output(['magick',f,'-alpha','off','-depth','8','rgb:-'])
    return w,h,(lambda x,y:tuple(b[3*(y*w+x):3*(y*w+x)+3]))
LX,RX,CY=590,1059,1184
lum=sum
def edge(px,x,y,dx,dy,a,b,name):
    """distance in px from the centre to the pill's edge: strongest colour step between a and b"""
    d=lambda n:sum(abs(p-q) for p,q in zip(px(x+dx*n,y+dy*n),px(x+dx*(n+1),y+dy*(n+1))))
    return max(range(a,b),key=d)
def ring(px,x,y,dx,dy,tint):
    """first and last px of the coloured ring outside the pill on that side, or None"""
    n=[i for i in range(38 if dy else 58,90) if tint(px(x+dx*i,y+dy*i))]
    return (n[0],n[-1]) if n else None
blue=lambda p:p[2]-p[0]>40
green=lambda p:p[1]-p[0]>25
for f in 'before-rest','before-recording','before-rest2','after-rest','after-recording','after-rest2':
    w,h,px=load(f'{D}/{f}.png'); rec='recording' in f
    # panel: column at its left part, where only its grey shows; grey 215..232 against page white/off-white
    inside=lambda x,y:max(px(x,y))<=234
    x0=530; ys=[y for y in range(1060,2060) if inside(x0,y)]; top,bot=ys[0],ys[-1]
    yb=1930; xs=[x for x in range(420,1240) if inside(x,yb)]
    print(f'{f:17} panel {(xs[-1]-xs[0]+1)/S:g} x {(bot-top+1)/S:g} pt, left {xs[0]/S:g}, top {top/S:g}')
    for name,cx,mic in((('x' if rec else 'menu'),LX,False),(('ok' if rec else 'mic'),RX,not rec)):
        fill=blue if mic else (lambda p:min(p)>=(230 if name=='menu' else 240))
        def ext(dx,dy,seed):
            n=seed
            while fill(px(cx+dx*(n+1),CY+dy*(n+1))): n+=1
            return n
        L,R=ext(-1,0,40),ext(1,0,40); 
        # columns read 19 px right of the centre, just beside the glyph, on the flat part
        cx0=cx; cxv=cx+19
        def v(d):
            n=5
            while fill(px(cxv,CY+d*(n+1))): n+=1
            return n
        T,B=v(-1),v(1)
        line=f'   {name:4} {(L+R+1)/S:g} x {(T+B+1)/S:g} pt, left {(cx-L)/S:g}, top {(CY-T)/S:g} ({(CY-T-top)/S:g} under the panel top)'
        t=blue if not rec else green
        if name in('mic','ok'):
            sides={k:ring(px,cx if dx else cxv,CY,dx,dy,t) for k,(dx,dy) in dict(left=(-1,0),right=(1,0),top=(0,-1),bottom=(0,1)).items()}
            if all(sides.values()) :
                a,b,c,d=(sides[k][1] for k in('left','right','top','bottom'))
                line+=f' | ring {(a+b+1)/S:g} x {(c+d+1)/S:g} pt, left {(cx-a)/S:g}, top {(CY-c)/S:g}, stroke px '+', '.join(f'{k} {v[1]-v[0]+1}' for k,v in sides.items())
            else: line+=f' | ring sides {sides}'
        print(line)
