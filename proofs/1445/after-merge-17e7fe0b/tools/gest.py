"""gest.py <x> <y> <gesture>: axe batch steps for a review gesture, from the space bar at (x, y).
One `touch --down` per sample (a second --down moves the finger), at the unit tests' cadence, then the lift.
Needs AXE_HID_STABILIZATION_MS=0. The cadence delivered is in the keyboard's trace; measure.py checks it."""
import sys
x,y,g=float(sys.argv[1]),float(sys.argv[2]),sys.argv[3]
F=1/60
def line(dx,dy,n,dt): return [(dx/n,dy/n,dt)]*n
def rest(m,s=.4): return [(m[0][0],m[0][1],s+m[0][2])]+m[1:]
G={
 'back-quick': line(-60,15,4,1/120)+line(30,7.5,2,1/120),
 'rest-slant': line(-40,0,20,F)+rest(line(-60,30,30,F)),
 'back-short': line(-52,20.28,4,F)+line(3,1.17,1,F),
 'rest-slant-3': line(-40,0,20,F)+rest(line(-60,30,3,F)),
 'drift-rest-small': line(-52,20.28,4,F)+rest(line(-5,3,1,F)),
 'height-rest': line(0,11,1,.049)+line(0,-11,11,.034)+rest(line(-15,8,1,.049)), # 34 ms asked, 40 to 50 delivered: over 50 would be a rest,
}
print(f'touch -x {x} -y {y} --down')
for i,(dx,dy,dt) in enumerate(G[g]):
    print(f'sleep {.8 if i==0 else dt:.4f}'); x+=dx; y+=dy; print(f'touch -x {x:.3f} -y {y:.3f} --down')
print('sleep 0.05'); print(f'touch -x {x:.3f} -y {y:.3f} --up')
