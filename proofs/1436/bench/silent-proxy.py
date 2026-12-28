# Accepts connections on a local port and never answers. It opens no connection itself.
import socket, sys, threading
s = socket.create_server(("127.0.0.1", 0)); print(s.getsockname()[1], flush=True)
def hold(c):
    while True:
        b = c.recv(4096)
        if not b: return
        print("received:", b.split(b"\r\n")[0].decode("latin1"), "| sent: 0 bytes", flush=True)
while True: threading.Thread(target=hold, args=(s.accept()[0],), daemon=True).start()
