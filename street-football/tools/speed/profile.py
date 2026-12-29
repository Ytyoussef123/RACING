#!/usr/bin/env python3
"""Runs a Godot scene with the engine's own script profiler and prints the functions by their own time.
usage: profile.py OUT.json PROJECT SCENE [-- args for the scene]   (env GODOT=binary, NATIVE=1: also the engine's functions, TOP=60 lines, SKIP=120 pictures at the start: loading)"""
import json, os, socket, struct, subprocess, sys, threading

SKIP = int(os.environ.get("SKIP", 120))

def enc(v):
    if isinstance(v, bool): return struct.pack("<II", 1, int(v))
    if isinstance(v, int): return struct.pack("<Iq", 2 | 1 << 16, v)
    if isinstance(v, str):
        b = v.encode(); return struct.pack("<II", 4, len(b)) + b + b"\0" * (-len(b) % 4)
    if isinstance(v, list): return struct.pack("<II", 28, len(v)) + b"".join(enc(x) for x in v)
    raise TypeError(v)

class Dec:
    def __init__(s, b): s.b, s.o = b, 0
    def u(s): v = struct.unpack_from("<I", s.b, s.o)[0]; s.o += 4; return v
    def one(s):
        h = s.u(); t, f = h & 0xff, h >> 16
        if t == 0: return None
        if t == 1: return bool(s.u())
        if t == 2:
            if f & 1: v = struct.unpack_from("<q", s.b, s.o)[0]; s.o += 8
            else: v = struct.unpack_from("<i", s.b, s.o)[0]; s.o += 4
            return v
        if t == 3:
            if f & 1: v = struct.unpack_from("<d", s.b, s.o)[0]; s.o += 8
            else: v = struct.unpack_from("<f", s.b, s.o)[0]; s.o += 4
            return v
        if t in (4, 21):
            n = s.u(); v = s.b[s.o:s.o + n].decode("utf8", "replace"); s.o += n + (-n % 4); return v
        if t == 28:
            n = s.u() & 0x7fffffff; return [s.one() for _ in range(n)]
        raise ValueError("type %d" % t)

def main():
    out, project, scene = sys.argv[1:4]
    extra = sys.argv[4:]
    srv = socket.socket(); srv.bind(("127.0.0.1", 0)); srv.listen(1)
    port = srv.getsockname()[1]
    cmd = [os.environ.get("GODOT", "godot"), "--headless", "--fixed-fps", "60", "--path", project,
           "--remote-debug", "tcp://127.0.0.1:%d" % port, scene] + extra
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    lines = []
    c, _ = srv.accept()
    def send(msg, data): b = enc([msg, 1, data]); c.sendall(struct.pack("<I", len(b)) + b)
    names, acc, frames, seen, printed = {}, {}, [0], [0], []
    def pump():
        buf = b""
        while True:
            try: d = c.recv(1 << 20)
            except OSError: return
            if not d: return
            buf += d
            while len(buf) >= 4:
                n = struct.unpack_from("<I", buf)[0]
                if len(buf) < 4 + n: break
                pk, buf = buf[4:4 + n], buf[4 + n:]
                try: m = Dec(pk).one()
                except Exception: continue
                if m[0] == "servers:function_signature": names[m[2][1]] = m[2][0]
                elif m[0] == "servers:profile_frame":
                    a = m[2]; seen[0] += 1
                    if seen[0] <= SKIP: continue
                    frames[0] += 1
                    # frame, frame_time, process, physics, physics_frame, script_time, n_servers..., n_funcs*5
                    i = 6; ns = a[i]; i += 1
                    for _ in range(ns):
                        i += 1; k = a[i]; i += 1 + k
                    k = a[i]; i += 1
                    for j in range(i, i + k, 5):
                        r = acc.setdefault(a[j], [0, 0.0, 0.0]); r[0] += a[j + 1]; r[1] += a[j + 2]; r[2] += a[j + 3]
                elif m[0] == "output": printed.extend(m[2][0])
                elif m[0] == "debug_enter": print("DEBUG BREAK", m[2]); send("continue", [])
    threading.Thread(target=pump, daemon=True).start()
    send("profiler:servers", [True, [16384, os.environ.get("NATIVE") == "1"]])
    for l in p.stdout: lines.append(l)
    p.wait()
    text = "".join(lines)
    speed = [l for l in text.splitlines() if l.startswith("SPEED")]
    print(speed or text[-3000:])
    f = max(1, frames[0])
    rows = [dict(name=names.get(s, "?"), calls=v[0] / f, total=1000 * v[2] / f, own=1000 * v[1] / f) for s, v in acc.items()]
    rows.sort(key=lambda r: -r["own"])
    json.dump(dict(frames=f, rows=rows, speed=speed), open(out, "w"))
    print("frames", f, "sum of own ms", round(sum(r["own"] for r in rows), 3))
    for r in rows[:int(os.environ.get("TOP", 60))]:
        print("%7.3f own %7.3f all %8.1f calls  %s" % (r["own"], r["total"], r["calls"], r["name"].replace("res://scripts/", "")))
main()
