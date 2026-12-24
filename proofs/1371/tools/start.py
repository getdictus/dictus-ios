import sys; from simlib import *
name, dev, app = sys.argv[1:4]
s = Sim(name, dev, runtime=(sys.argv[4] if len(sys.argv)>4 else "iOS-27-2")); open(f"{S}/{name}.udid","w").write(s.u)
s.setup(app)
