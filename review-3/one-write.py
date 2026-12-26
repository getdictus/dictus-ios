# How many write(2) calls does bash's echo make for one record? A datagram socket keeps each apart.
import socket,subprocess
for n in (50,200,900,1100,3000):
    a,b=socket.socketpair(socket.AF_UNIX,socket.SOCK_DGRAM)
    for s in (a,b): s.setsockopt(socket.SOL_SOCKET,socket.SO_SNDBUF,65536); s.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,65536)
    subprocess.run(['/bin/bash','-c','echo "$1|123|cancelled|1798297059|sh|$2"','x','99999.1798297059.32767','d'*n],stdout=b,check=True)
    b.close(); a.setblocking(False); L=[]
    try:
        while True:
            x=a.recv(65536)
            if not x: break
            L.append(len(x))
    except OSError: pass
    print(f'folder name of {n}: writes {L}')
