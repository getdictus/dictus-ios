from sess import *
s = attach("k4a-pro13"); C = f"{S}/caps/{s.name}"; s.host()
turn(s, "left"); s.shot(f"{C}/after-hot-landscape.png"); turn(s, "right"); s.shot(f"{C}/after-hot-portrait.png"); s.delete()
