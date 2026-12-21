"""Realistic human bodies from MakeHuman (CC0 since 2020: base mesh, targets, skeleton).

Builds a man and a woman with MakeHuman's own shape sliders (adult, average
build, ideal proportions, a little more muscle tone), cuts them down to a
phone-friendly triangle count and writes a sample file for checking.

  python3 tools/mh_body.py <makehuman/data dir> <out.json> [tris]

The makehuman data comes from github.com/makehumancommunity/makehuman
(makehuman/data/3dobjs/base.obj, targets/macrodetails, rigs).
"""
import sys, json, numpy as np
import fast_simplification as fs

DATA = sys.argv[1]
OUT = sys.argv[2]
TRIS = int(sys.argv[3]) if len(sys.argv) > 3 else 6000


def load_obj(path):
    V, F, G = [], [], []
    g = ""
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("g "):
            g = line.split()[1]
        elif line.startswith("f "):
            F.append([int(p.split("/")[0]) - 1 for p in line.split()[1:]])
            G.append(g)
    return np.array(V), F, G


def target(name):
    d = {}
    for line in open(f"{DATA}/targets/macrodetails/{name}.target"):
        if line[0] in "#\n":
            continue
        p = line.split()
        d[int(p[0])] = np.array([float(p[1]), float(p[2]), float(p[3])])
    return d


def apply(V, name, w):
    if w <= 0:
        return
    for k, dv in target(name).items():
        V[k] += dv * w


def body(sex, muscle, weight):
    """muscle / weight: 0 = average, +1 = max, -1 = min (MakeHuman's sliders)."""
    V, F, G = load_obj(f"{DATA}/3dobjs/base.obj")
    mus = [("averagemuscle", 1 - abs(muscle)), ("maxmuscle" if muscle > 0 else "minmuscle", abs(muscle))]
    wt = [("averageweight", 1 - abs(weight)), ("maxweight" if weight > 0 else "minweight", abs(weight))]
    for m, mw in mus:
        for w, ww in wt:
            apply(V, f"universal-{sex}-young-{m}-{w}", mw * ww)
            apply(V, f"proportions/{sex}-young-{m}-{w}-idealproportions", mw * ww)
    for race in ("african", "asian", "caucasian"):
        apply(V, f"{race}-{sex}-young", 1 / 3)
    V = V * 0.1                     # decimetres -> metres
    keep = [f for f, g in zip(F, G) if g == "body"]
    tris = []
    for f in keep:
        for k in range(1, len(f) - 1):
            tris.append([f[0], f[k], f[k + 1]])
    T = np.array(tris)
    used = np.unique(T)
    remap = -np.ones(len(V), int)
    remap[used] = np.arange(len(used))
    Vb, Tb = V[used], remap[T]
    Vb[:, 1] -= Vb[:, 1].min()      # feet on the ground
    Vb[:, 2] *= -1                  # face -Z (our forward)
    Vb[:, 0] *= -1
    Vs, Ts = fs.simplify(Vb.astype(np.float32), Tb.astype(np.int32), target_count=TRIS)
    # eyes: MakeHuman's eye helper spheres, simplified
    eyes = []
    Vall, Fall, Gall = V, F, G
    for side in ("l", "r"):
        idx = sorted({i for f, g in zip(Fall, Gall) if g == f"helper-{side}-eye" for i in f})
        if idx:
            P = Vall[idx].copy()
            P[:, 1] -= (V[used][:, 1].min())
            P[:, 2] *= -1
            P[:, 0] *= -1
            eyes.append({"c": P.mean(0).tolist(), "r": float(np.linalg.norm(P - P.mean(0), axis=1).mean())})
    print(sex, len(Vb), "verts", len(Tb), "tris ->", len(Ts), "tris, height", round(float(Vs[:, 1].max()), 3))
    return {"v": Vs.reshape(-1).round(4).tolist(), "i": Ts.reshape(-1).tolist(), "eyes": eyes}


res = {"m": body("male", 0.35, -0.2), "f": body("female", 0.0, -0.1)}
json.dump(res, open(OUT, "w"))
