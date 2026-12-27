"""Writes sky.glb: an inward-facing sphere around the map. Usage: make_sky.py out.glb [radius_m]"""
import json, math, struct, sys
out = sys.argv[1]; R = float(sys.argv[2]) if len(sys.argv) > 2 else 2000.0
N, M = 24, 48
pos, nrm, uv, idx = [], [], [], []
for i in range(N + 1):
    a = math.pi * i / N
    for j in range(M + 1):
        b = 2 * math.pi * j / M
        d = (math.sin(a) * math.cos(b), math.cos(a), math.sin(a) * math.sin(b))
        pos.append(tuple(c * R for c in d)); nrm.append(tuple(-c for c in d)); uv.append((j / M, i / N))
def add(*t):
    p, q, r = (pos[k] for k in t)
    u, v = [q[k]-p[k] for k in range(3)], [r[k]-p[k] for k in range(3)]
    n = (u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0])
    if sum(c*c for c in n) < 1e-3: return  # collapsed at the poles
    idx.extend(t if sum(n[k]*p[k] for k in range(3)) < 0 else (t[0], t[2], t[1]))
for i in range(N):
    for j in range(M):
        k = i * (M + 1) + j
        add(k, k + 1, k + M + 2); add(k, k + M + 2, k + M + 1)
pack = lambda rows: b"".join(struct.pack("<%df" % len(r), *r) for r in rows)
parts = [pack(pos), pack(nrm), pack(uv), struct.pack("<%dH" % len(idx), *idx)]
views, off = [], 0
for i, p in enumerate(parts):
    views.append({"buffer": 0, "byteOffset": off, "byteLength": len(p), "target": 34963 if i == 3 else 34962}); off += len(p)
blob = b"".join(parts); blob += b"\0" * (-len(blob) % 4)
n = len(pos)
acc = [{"bufferView": 0, "componentType": 5126, "count": n, "type": "VEC3", "min": [min(p[i] for p in pos) for i in range(3)], "max": [max(p[i] for p in pos) for i in range(3)]},
       {"bufferView": 1, "componentType": 5126, "count": n, "type": "VEC3"}, {"bufferView": 2, "componentType": 5126, "count": n, "type": "VEC2"},
       {"bufferView": 3, "componentType": 5123, "count": len(idx), "type": "SCALAR"}]
g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "Sky"}], "materials": [{"name": "SkySlot"}],
     "meshes": [{"name": "Sky", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
     "buffers": [{"byteLength": len(blob)}], "bufferViews": views, "accessors": acc}
j = json.dumps(g).encode(); j += b" " * (-len(j) % 4)
with open(out, "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob)))
    f.write(struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
print("sky:", n, "vertices,", len(idx) // 3, "triangles")
