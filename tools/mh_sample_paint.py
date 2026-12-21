# Sample underwear paint for the MakeHuman bodies (tools/mh_body.py -> /tmp/mh_bodies.json -> /tmp/mh_sample.json for tests/mh_sheet.gd).
import json, numpy as np, sys
d = json.load(open('/tmp/mh_bodies.json'))
SKIN = {"m": [0.80, 0.62, 0.50], "f": [0.86, 0.68, 0.56]}
UW = {"m": [0.12, 0.16, 0.28], "f": [0.62, 0.16, 0.24]}
out = {}
for sx in ("m", "f"):
    V = np.array(d[sx]["v"]).reshape(-1, 3); T = np.array(d[sx]["i"]).reshape(-1, 3)
    H = V[:, 1].max()
    # smooth normals
    N = np.zeros_like(V)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    for k in range(3): np.add.at(N, T[:, k], fn)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    zc = np.median(V[(V[:, 1] > 0.6 * H) & (V[:, 1] < 0.75 * H)][:, 2])
    def fields(p):
        x, y, z = p
        ax = abs(x)
        torso = 0.20 - ax                                   # arms and hands never
        yw = (0.545 if sx == "f" else 0.555) * H            # waistband
        yb = 0.47 * H + 0.30 * max(ax - 0.02, 0.0)          # leg openings rise to the hips
        briefs = min(yw - y, y - yb, torso)
        if sx == "f":
            cy = 0.712 * H                                  # bust line
            front = zc - z                                  # > 0 in front of the body's middle
            cups = 1.0 - ((ax - 0.083) / 0.078) ** 2 - ((y - cy) / (0.05 * H)) ** 2
            cups = min(cups * 0.05, front - 0.005)
            gore = min(0.03 - ax, 0.022 * H - abs(y - (cy - 0.012 * H)), front)   # between the cups
            band = min(0.022 * H - abs(y - (cy - 0.035 * H)), 0.17 - ax)
            cups = max(cups, gore)
            strap = min(0.012 - abs(ax - 0.088), y - cy, 0.818 * H - y)
            return max(briefs, min(max(cups, band, strap), torso))
        return briefs
    P, Nn, C = [], [], []
    def emit(ps, ns, col):
        for p, n in zip(ps, ns): P.append(p); Nn.append(n); C.append(col)
    for t in T:
        ps = [V[i] for i in t]; ns = [N[i] for i in t]
        f = [fields(p) for p in ps]
        ins = [v > 0 for v in f]
        if all(ins) or not any(ins):
            emit(ps, ns, UW[sx] if ins[0] else SKIN[sx]); continue
        # split along f = 0
        for want, col in ((True, UW[sx]), (False, SKIN[sx])):
            poly = []
            for k in range(3):
                a, b = k, (k + 1) % 3
                if ins[a] == want: poly.append((ps[a], ns[a]))
                if ins[a] != ins[b]:
                    u = f[a] / (f[a] - f[b])
                    poly.append((ps[a] + (ps[b] - ps[a]) * u, ns[a] + (ns[b] - ns[a]) * u))
            for k in range(1, len(poly) - 1):
                emit([poly[0][0], poly[k][0], poly[k + 1][0]], [poly[0][1], poly[k][1], poly[k + 1][1]], col)
    out[sx] = {"p": np.array(P).reshape(-1).round(4).tolist(), "n": np.array(Nn).reshape(-1).round(3).tolist(),
               "c": np.array(C).reshape(-1).tolist(), "eyes": d[sx]["eyes"]}
    print(sx, len(P) // 3, "tris painted")
json.dump(out, open('/tmp/mh_sample.json', 'w'))
