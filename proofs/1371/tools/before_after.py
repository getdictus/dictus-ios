import sys; from sess import *
name, tag, app = sys.argv[1:4]
s = attach(name)
if app != "-": s.install(app); s.group = sim("get_app_container", s.u, APP, "group.solutions.pivi.dictus").stdout.strip()
print("host", s.host()); pages(s, f"{tag}-portrait", 0)
turn(s, "left"); print("host", s.host()); pages(s, f"{tag}-landscape", 0); turn(s, "right")
print(s.log("padGridHeight", 2))
