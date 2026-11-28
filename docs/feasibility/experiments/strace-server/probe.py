import socket, sys, time, urllib.request, hashlib, base64, os
con = sys.argv[1]
t0 = time.time()
while time.time() - t0 < 50:
    try:
        if 'Server is' in open(con, errors='replace').read() or 'dust2' in open(con, errors='replace').read(): break
    except FileNotFoundError: pass
    time.sleep(1)
time.sleep(8)
print('probe start', round(time.time()-t0,1))
# UDP info/getchallenge style out-of-band queries
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(3)
for q in (b'\xff\xff\xff\xffinfo 48', b'\xff\xff\xff\xffgetchallenge'):
    s.sendto(q, ('127.0.0.1', 27015))
    try: print('udp reply', q[4:], len(s.recvfrom(4096)[0]), 'bytes')
    except Exception as e: print('udp', q[4:], 'no reply', e)
# HTTP health on the WS port
try:
    print('healthz', urllib.request.urlopen('http://127.0.0.1:27016/healthz', timeout=3).status)
except Exception as e: print('healthz error', e)
# Raw WebSocket upgrade then a binary frame carrying the same out-of-band query
c = socket.create_connection(('127.0.0.1', 27016), timeout=3)
key = base64.b64encode(os.urandom(16)).decode()
c.sendall(f'GET /ws HTTP/1.1\r\nHost: 127.0.0.1:27016\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n'.encode())
print('ws handshake:', c.recv(512).split(b'\r\n')[0])
payload = b'\xff\xff\xff\xffinfo 48'; mask = os.urandom(4)
c.sendall(bytes([0x82, 0x80 | len(payload)]) + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))
try: print('ws reply bytes', len(c.recv(4096)))
except Exception as e: print('ws no reply', e)
c.close()
