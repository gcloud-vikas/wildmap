"""Realistic human bodies from MakeHuman (CC0 since 2020: base mesh, targets, skeleton
weights) -> assets/body/body.json for Medium graphics and up.

  python3 tools/mh_body.py <makehuman/data dir> [tris] [out.json] [head tris]
  (the game uses 6800 2600 -> assets/body/body.json for High/Ultra and
   3500 1400 -> assets/body/body_lo.json for Medium: the head gets its own share)

makehuman/data comes from github.com/makehumancommunity/makehuman (sparse checkout of
makehuman/data/3dobjs, targets/macrodetails, rigs).

Three bodies: "m" (man), "f" (woman) and "k" (a child, for the town's kids; boys and
girls share it, clothes tell them apart). Each one:
  * is shaped with MakeHuman's own sliders (young adult / child, ideal proportions,
    a mixed ethnic average),
  * is posed onto our skeleton: arms down by the sides (MakeHuman's are out in an A),
    legs straight, hips at 0.95 m and the legs 0.46 + 0.44 m like the box people (so
    sitting, driving and walking line up), everything else in its own proportions,
  * is skinned to our 14 bones from MakeHuman's own weights,
  * is cut down to a phone-friendly triangle count,
  * gets simple eyeballs (region 1) for the game to paint.
Each body also carries its own skeleton ("rest": parent-relative bone offsets), so the
game puts the joints where this body bends.
"""
import sys, json, numpy as np
import fast_simplification as fs

DATA = sys.argv[1]
TRIS = int(sys.argv[2]) if len(sys.argv) > 2 else 6000
OUT = sys.argv[3] if len(sys.argv) > 3 else __file__.rsplit('/', 2)[0] + '/assets/body/body.json'
# Triangles kept for the head on its own (0: cut the whole body evenly, as before).
# The game uses 6800 / head 2600 for body.json and 3500 / head 1400 for body_lo.json.
HEAD_TRIS = int(sys.argv[4]) if len(sys.argv) > 4 else 0

OUR = ["hips", "spine", "chest", "head", "ua_l", "la_l", "ua_r", "la_r",
       "th_l", "sh_l", "ft_l", "th_r", "sh_r", "ft_r"]
PARENT = {"hips": None, "spine": "hips", "chest": "spine", "head": "chest", "ua_l": "chest",
          "la_l": "ua_l", "ua_r": "chest", "la_r": "ua_r", "th_l": "hips", "sh_l": "th_l",
          "ft_l": "sh_l", "th_r": "hips", "sh_r": "th_r", "ft_r": "sh_r"}
HIPS_Y, THIGH, SHIN = 0.95, 0.46, 0.44


def our_bone(mh):
    """MakeHuman bone -> ours."""
    s = "_l" if mh.endswith(".L") else ("_r" if mh.endswith(".R") else "")
    b = mh.split(".")[0]
    if b in ("root",) or b.startswith("pelvis"):
        return "hips"
    if b in ("spine05", "spine04", "spine03"):
        return "spine"
    # (MakeHuman's "levator05/06" are face muscles - cheeks and upper lip - not
    # the shoulder's levator: on the chest they stretched the face sideways
    # every time the head turned. They fall through to the head below.)
    if b in ("spine02", "spine01") or b.startswith(("clavicle", "breast", "special04")):
        return "chest"
    if b.startswith(("shoulder", "upperarm")):
        return "ua" + s
    if b.startswith(("lowerarm", "wrist", "metacarpal", "finger")):
        return "la" + s
    if b.startswith("upperleg"):
        return "th" + s
    if b.startswith("lowerleg"):
        return "sh" + s
    if b.startswith(("foot", "toe")):
        return "ft" + s
    return "head"      # neck, head, jaw, eyes, face muscles, tongue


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


_tcache = {}


def target(name):
    if name not in _tcache:
        d = {}
        for line in open(f"{DATA}/targets/macrodetails/{name}.target"):
            if line[0] in "#\n":
                continue
            p = line.split()
            d[int(p[0])] = np.array([float(p[1]), float(p[2]), float(p[3])])
        _tcache[name] = d
    return _tcache[name]


def apply(V, name, w):
    if w > 0:
        for k, dv in target(name).items():
            V[k] += dv * w


def shaped(V0, sexes, age, muscle, weight):
    """sexes: [(sex, share)]; muscle / weight: 0 = average, +1 = max, -1 = min."""
    V = V0.copy()
    mus = [("averagemuscle", 1 - abs(muscle)), ("maxmuscle" if muscle > 0 else "minmuscle", abs(muscle))]
    wt = [("averageweight", 1 - abs(weight)), ("maxweight" if weight > 0 else "minweight", abs(weight))]
    for sex, sh in sexes:
        for m, mw in mus:
            for w, ww in wt:
                apply(V, f"universal-{sex}-{age}-{m}-{w}", sh * mw * ww)
                apply(V, f"proportions/{sex}-{age}-{m}-{w}-idealproportions", sh * mw * ww)
        for race in ("african", "asian", "caucasian"):
            apply(V, f"{race}-{sex}-{age}", sh / 3)
    V = V * 0.1                        # decimetres -> metres
    V[:, 0] *= -1                      # face -Z, the character's left at -X
    V[:, 2] *= -1
    return V


def rot_to(a, b):
    """Rotation taking unit vector a onto unit vector b."""
    v = np.cross(a, b)
    c = float(np.dot(a, b))
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3)
    vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + vx + vx @ vx * (1 / (1 + c))


def build(key, V0, F, G, W, sexes, age, muscle, weight, smul=1.0):
    V = shaped(V0, sexes, age, muscle, weight)
    J = {}
    for f, g in zip(F, G):
        if g.startswith("joint-"):
            J.setdefault(g[6:], set()).update(f)
    J = {k: V[list(v)].mean(0) for k, v in J.items()}
    ground = V[[i for f, g in zip(F, G) if g == "body" for i in f]][:, 1].min()
    V[:, 1] -= ground
    for k in J:
        J[k] = J[k] - np.array([0, ground, 0])
    # ---- our skeleton for this body
    hip_c = (J["l-upper-leg"] + J["r-upper-leg"]) / 2
    legs = np.mean([J[f"{s}-upper-leg"][1] - J[f"{s}-ankle"][1] for s in "lr"])
    # one scale for the whole body (legs then stretched to our lengths); smul < 1
    # keeps her a little shorter than him above the hips, like real people
    S = (THIGH + SHIN) / legs * smul
    O_hip = np.array([0, HIPS_Y, 0])

    def torso(p):
        return O_hip + (p - hip_c) * S
    gr = {"hips": O_hip, "spine": torso(J["spine-3"]) * [0, 1, 0], "chest": torso(J["spine-1"]) * [0, 1, 0],
          "head": torso(J["head"]) * [0, 1, 0]}
    T = {}                             # bone -> (A, O, R, K, d)
    for b in ("hips", "spine", "chest", "head"):
        T[b] = (hip_c, O_hip, np.eye(3), S, np.array([0, 1.0, 0]))
    for s, our in (("l", "_l"), ("r", "_r")):
        out = -1.0 if s == "l" else 1.0
        # arms: down by the sides, a little out, natural lengths
        sh_, el, wr = J[f"{s}-shoulder"], J[f"{s}-elbow"], J[f"{s}-hand"]
        e = np.array([out * np.sin(np.radians(7)), -np.cos(np.radians(7)), 0])
        ua_o = torso(sh_)
        ua_len = np.linalg.norm(el - sh_) * S
        la_len = np.linalg.norm(wr - el) * S
        d = (el - sh_) / np.linalg.norm(el - sh_)
        T["ua" + our] = (sh_, ua_o, rot_to(d, e), S, d)
        la_o = ua_o + e * ua_len
        d2 = (wr - el) / np.linalg.norm(wr - el)
        T["la" + our] = (el, la_o, rot_to(d2, e), S, d2)
        gr["ua" + our], gr["la" + our] = ua_o, la_o
        # legs: straight down, our lengths
        hp, kn, an = J[f"{s}-upper-leg"], J[f"{s}-knee"], J[f"{s}-ankle"]
        th_o = torso(hp)
        th_o[1] = HIPS_Y
        dn = np.array([0, -1.0, 0])
        d3 = (kn - hp) / np.linalg.norm(kn - hp)
        T["th" + our] = (hp, th_o, rot_to(d3, dn), THIGH / np.linalg.norm(kn - hp), d3)
        sh_o = th_o + dn * THIGH
        d4 = (an - kn) / np.linalg.norm(an - kn)
        T["sh" + our] = (kn, sh_o, rot_to(d4, dn), SHIN / np.linalg.norm(an - kn), d4)
        ft_o = sh_o + dn * SHIN
        T["ft" + our] = (an, ft_o, rot_to(d4, dn), S, d4)
        gr["th" + our], gr["sh" + our], gr["ft" + our] = th_o, sh_o, ft_o

    def xf(b, P):
        A, O, R, K, d = T[b]
        q = P - A
        along = q @ d
        q = q * S + np.outer(along * (K - S), d)
        return O + q @ R.T
    # ---- skin weights onto our bones, then pose every vertex
    Bw = np.zeros((len(V), len(OUR)))
    for mb, lst in W.items():
        bi = OUR.index(our_bone(mb))
        for vi, w in lst:
            Bw[vi, bi] += w
    Bw /= np.maximum(Bw.sum(1, keepdims=True), 1e-9)
    P = np.zeros_like(V)
    for bi, b in enumerate(OUR):
        sel = Bw[:, bi] > 0
        P[sel] += Bw[sel, bi:bi + 1] * xf(b, V[sel])
    P[:, 1] -= min(0.0, P[[i for f, g in zip(F, G) if g == "body" for i in f]][:, 1].min())
    # ---- body triangles, cut down
    def tris(group):
        out = []
        for f, g in zip(F, G):
            if g == group:
                for k in range(1, len(f) - 1):
                    out.append([f[0], f[k], f[k + 1]])
        return np.array(out)
    Tb = tris("body")
    used = np.unique(Tb)
    if HEAD_TRIS > 0:
        # The head (face, ears, scalp) is cut down on its own with a bigger
        # share: cut evenly with the body, the face kept too few triangles and
        # came out creased and melted-looking. The neck seam is kept exactly
        # (pyfqmr preserve_border) so the two halves weld back together.
        import pyfqmr
        hb = OUR.index("head")
        neck_y = gr["head"][1] - 0.03
        hv = (Bw[:, hb] > 0.5) & (P[:, 1] > neck_y)
        is_head = hv[Tb].all(1)
        parts = []
        for sel, count in ((is_head, HEAD_TRIS), (~is_head, TRIS - HEAD_TRIS)):
            T = Tb[sel]
            u = np.unique(T)
            m = pyfqmr.Simplify()
            m.setMesh(P[u].astype(np.float64), np.searchsorted(u, T).astype(np.int32))
            m.simplify_mesh(target_count=int(count), aggressiveness=5, preserve_border=True, verbose=False)
            pv, pt, _ = m.getMesh()
            parts.append((pv, pt))
        # weld the two halves along the seam (identical border positions)
        allv = np.concatenate([parts[0][0], parts[1][0]])
        allt = np.concatenate([parts[0][1], parts[1][1] + len(parts[0][0])])
        wkey = {}
        remap = np.zeros(len(allv), int)
        keep = []
        for i, v in enumerate(np.round(allv, 6)):
            k = tuple(v)
            if k not in wkey:
                wkey[k] = len(keep)
                keep.append(allv[i])
            remap[i] = wkey[k]
        Vs = np.array(keep, np.float32)
        Ts = remap[allt].astype(np.int32)
        Ts = Ts[(Ts[:, 0] != Ts[:, 1]) & (Ts[:, 1] != Ts[:, 2]) & (Ts[:, 0] != Ts[:, 2])]
        print("  head", int(is_head.sum()), "->", len(parts[0][1]), "tris; body", int((~is_head).sum()), "->", len(parts[1][1]))
    else:
        Vs, Ts = fs.simplify(P[used].astype(np.float32), np.searchsorted(used, Tb).astype(np.int32), target_count=TRIS)
    # weights for the new vertices: from the nearest original body vertex
    src = P[used]
    near = np.array([np.argmin(((src - v) ** 2).sum(1)) for v in Vs])
    Ws = Bw[used][near]
    verts, idx, wts, reg = [Vs], [Ts], [Ws], [np.zeros(len(Ts), int)]
    n = len(Vs)
    for side in ("l", "r"):
        Te = tris(f"helper-{side}-eye")
        ue = np.unique(Te)
        verts.append(P[ue])
        idx.append(np.searchsorted(ue, Te) + n)
        wts.append(np.tile(np.eye(len(OUR))[OUR.index("head")], (len(ue), 1)))
        reg.append(np.ones(len(Te), int))
        n += len(ue)
    Vf = np.concatenate(verts)
    Tf = np.concatenate(idx)
    Wf = np.concatenate(wts)
    Rf = np.concatenate(reg)
    jj, ww = [], []
    for w in Wf:
        o = np.argsort(-w)[:4]
        s = w[o].sum()
        jj += [int(x) for x in o]
        ww += [round(float(w[x] / max(s, 1e-9)), 3) for x in o]
    rest = {}
    for b in OUR:
        p = PARENT[b]
        rest[b] = (gr[b] - (gr[p] if p else 0)).round(4).tolist()
    print(key, len(Vf), "verts", len(Tf), "tris, height", round(float(Vf[:, 1].max()), 3), "scale", round(S, 3),
          "shoulders", np.round(gr["ua_r"], 3), "head", np.round(gr["head"], 3))
    return {"v": Vf.reshape(-1).round(4).tolist(), "i": Tf.reshape(-1).tolist(), "j": jj, "w": ww,
            "r": Rf.tolist(), "rest": rest}


V0, F, G = load_obj(f"{DATA}/3dobjs/base.obj")
W = json.load(open(f"{DATA}/rigs/default_weights.mhw"))["weights"]
res = {"bones": OUR,
       "m": build("m", V0, F, G, W, [("male", 1.0)], "young", 0.35, -0.2),
       "f": build("f", V0, F, G, W, [("female", 1.0)], "young", 0.0, -0.1, 0.86),
       "k": build("k", V0, F, G, W, [("male", 0.5), ("female", 0.5)], "child", 0.0, 0.0)}
open(OUT, "w").write(json.dumps(res, separators=(",", ":")))
