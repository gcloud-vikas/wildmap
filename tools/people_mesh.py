# Turns Quaternius's free CC0 "Animated Men" / "Animated Women" people (USDA from the
# chibifire-stages/quaternius-stage mirror: models/AnimatedMen/SK_MaleCasual.usda,
# models/AnimatedWomen/SK_FemaleCasual.usda) into one joined, rigged body each for
# Wildmap's own skeleton (humanoid.gd BONES: arms down, facing -Z, default sizes).
# Keeps their faces (eyes) and hair as regions so the game can colour them.
# Writes assets/body/body.json.  Usage: python3 tools/people_mesh.py male.usda female.usda
import sys, json, numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from usda import read

OUR = ["hips", "spine", "chest", "head", "ua_l", "la_l", "ua_r", "la_r", "th_l", "sh_l", "ft_l", "th_r", "sh_r", "ft_r"]
OUR_POS = {"hips": (0, .95, 0), "spine": (0, 1.03, 0), "chest": (0, 1.29, 0), "head": (0, 1.61, 0),
           "ua_l": (-.3, 1.55, 0), "la_l": (-.3, 1.24, 0), "ua_r": (.3, 1.55, 0), "la_r": (.3, 1.24, 0),
           "th_l": (-.12, .95, 0), "sh_l": (-.12, .49, 0), "ft_l": (-.12, .05, 0),
           "th_r": (.12, .95, 0), "sh_r": (.12, .49, 0), "ft_r": (.12, .05, 0)}
BOX = {"m": {"chest": (.52, .28), "ua": (.15, .15), "la": (.12, .12), "th": (.19, .21), "sh": (.17, .19), "ft": (.18, .30), "head": (.28, .28)},
       "f": {"chest": (.46, .28), "ua": (.15, .15), "la": (.12, .12), "th": (.19, .21), "sh": (.17, .19), "ft": (.18, .30), "head": (.28, .28)}}


BUST_Y = 1.29       # her bust point (the chest bone's height)


def conv(p):        # USD Z-up, facing -Y  ->  ours Y-up, facing -Z
    p = np.atleast_2d(p)
    return np.stack([-p[:, 0], p[:, 2], p[:, 1]], 1)


def group(n):
    # retarget group of a model joint, and our bone that skins it
    parts = n.split("_")
    s = "L" if "L" in parts else ("R" if "R" in parts else "")
    o = s.lower()
    b = parts[0]
    if b in ("Neck", "Head", "Head_end"): return "head", "head"
    if b in ("Torso", "Shoulder"): return "torso", "chest"
    if b == "Abdomen": return "torso", "spine"
    if b in ("Hips", "Body", "Bone", "PoleTarget", "PoleTarget_L_end", "PoleTarget_R_end"): return "torso", "hips"
    if b == "UpperArm": return "ua_" + o, "ua_" + o
    if b == "LowerArm": return "la_" + o, "la_" + o
    if b in ("Palm", "MiddleHand", "Fingers", "Fingers_L_end", "Thumb1", "Thumb2") or b.startswith("Fingers") or b.startswith("Thumb"): return "hand_" + o, "la_" + o
    if b == "UpperLeg": return "th_" + o, "th_" + o
    if b in ("LowerLeg", "LowerLeg_L_end", "LowerLeg_R_end") or b.startswith("LowerLeg"): return "sh_" + o, "sh_" + o
    if b.startswith("Foot"): return "ft_" + o, "ft_" + o
    return "torso", "hips"


def build(path, sex):
    d = read(path)
    names = [j.split('/')[-1] for j in d['joints']]
    J = {n: conv(B[3, :3])[0] for n, B in zip(names, d['bind'])}
    me = d['meshes'][0]
    P = conv(me['p'])
    T = me['t']
    reg = np.array([1 if m == 'Eyes' else (2 if m.startswith('Hair') else 0) for m in me['m']])
    Jw = np.zeros((len(P), len(names)))
    for k in range(me['J'].shape[1]):
        np.add.at(Jw, (np.arange(len(P)), me['J'][:, k]), me['W'][:, k])
    groups = sorted(set(group(n)[0] for n in names))
    G = np.zeros((len(P), len(groups)))
    Bw = np.zeros((len(P), len(OUR)))
    for ji, n in enumerate(names):
        g, b = group(n)
        G[:, groups.index(g)] += Jw[:, ji]
        Bw[:, OUR.index(b)] += Jw[:, ji]
    G /= np.maximum(G.sum(1, keepdims=True), 1e-9)
    Bw /= np.maximum(Bw.sum(1, keepdims=True), 1e-9)
    dom = G.argmax(1)
    # --- torso: one smooth transform (keeps its shape), tapering hips -> shoulders
    hip, neck = J['Hips'], J['Neck']
    ys = (OUR_POS['head'][1] - 0.03 - OUR_POS['hips'][1]) / (neck[1] - hip[1])
    zl, zs = J['UpperLeg_L'][1], J['UpperArm_L'][1]
    sx_lo = abs(OUR_POS['th_l'][0] / J['UpperLeg_L'][0])
    sx_hi = abs(OUR_POS['ua_l'][0] / J['UpperArm_L'][0])
    tor = P[dom == groups.index('torso')]
    band = tor[(tor[:, 1] > zs - 0.6) & (tor[:, 1] < zs - 0.1)]
    sz = BOX[sex]['chest'][1] / max(np.ptp(band[:, 2]), 1e-3)

    def torso(v):
        t = np.clip((v[:, 1] - zl) / (zs - zl), 0, 1)
        sx = sx_lo + (sx_hi - sx_lo) * t
        return np.stack([v[:, 0] * sx, OUR_POS['hips'][1] + (v[:, 1] - hip[1]) * ys, (v[:, 2] - hip[2]) * sz], 1)
    out = {}
    out['torso'] = torso(P)
    # --- head: uniform, fitted to the head box width, hung from the torso's neck
    hd = P[dom == groups.index('head')]
    hreg = reg[T].max(1)
    skin_head = hd
    hw = np.ptp(hd[:, 0])
    hs = BOX[sex]['head'][0] * 1.08 / max(hw, 1e-3)
    nk = torso(neck[None])[0]
    out['head'] = nk + (P - neck) * hs
    # --- limbs: chains, each hung from the end of the one above
    def limb(gname, anchor, at, along_len, along_dir, box, arm, side):
        q = P[dom == groups.index(gname)] - J[anchor]
        if arm:
            thick = np.ptp(q[:, 2]) if len(q) else 1.0
        else:
            thick = np.ptp(q[:, 0]) if len(q) else 1.0
        dpt = np.ptp(q[:, 2] if not arm else q[:, 1]) if len(q) else 1.0
        sxz = (box[0] / max(thick, 1e-3), box[1] / max(dpt, 1e-3))
        dv = P - J[anchor]
        if arm:
            along = dv[:, 0] * side
            r = np.stack([side * dv[:, 1] * sxz[1], -along * along_len, dv[:, 2] * sxz[0]], 1)
        else:
            r = np.stack([dv[:, 0] * sxz[0], dv[:, 1] * along_len, dv[:, 2] * sxz[1]], 1)
        return at + r, sxz
    for o, side in (("l", -1), ("r", 1)):
        U = "_" + o.upper()
        # arm: our shoulder at the torso's mapped shoulder (x matches by construction)
        sh_at = torso(J['UpperArm' + U][None])[0]
        la_len = 0.31 / abs(J['LowerArm' + U][0] - J['UpperArm' + U][0])
        out['ua_' + o], s1 = limb('ua_' + o, 'UpperArm' + U, sh_at, la_len, 0, BOX[sex]['ua'], True, side)
        el = sh_at + np.array([0, -0.31, 0])
        fa_len = 0.26 / abs(J['Palm' + U][0] - J['LowerArm' + U][0])
        out['la_' + o], s2 = limb('la_' + o, 'LowerArm' + U, el, fa_len, 0, BOX[sex]['la'], True, side)
        wr = el + np.array([0, -0.26, 0])
        hsz = s2[0] * 0.78      # their hands are large for our arms
        dv = P - J['Palm' + U]
        out['hand_' + o] = wr + np.stack([side * dv[:, 1] * hsz, -dv[:, 0] * side * hsz * 0.9, dv[:, 2] * hsz], 1)
        # leg
        hp = torso(J['UpperLeg' + U][None])[0]
        th_len = 0.46 / abs(J['UpperLeg' + U][1] - J['LowerLeg' + U][1])
        out['th_' + o], _ = limb('th_' + o, 'UpperLeg' + U, hp, th_len, 0, BOX[sex]['th'], False, side)
        kn = hp + np.array([0, -0.46, 0])
        sh_len = 0.44 / abs(J['LowerLeg' + U][1] - J['Foot' + U][1])
        out['sh_' + o], s3 = limb('sh_' + o, 'LowerLeg' + U, kn, sh_len, 0, BOX[sex]['sh'], False, side)
        an = kn + np.array([0, -0.44, 0])
        dv = P - J['Foot' + U]
        fs = BOX[sex]['ft'][1] / max(np.ptp(P[dom == groups.index('ft_' + o)][:, 2]), 1e-3)
        out['ft_' + o] = an + dv * np.array([fs * 0.9, 1.0 * fs * 0.8, fs])
    Q = np.zeros_like(P)
    for gi, g in enumerate(groups):
        Q += G[:, gi:gi + 1] * out[g]
    # ground the feet
    Q[:, 1] -= Q[:, 1].min()
    if sex == "f":
        # Her bust sat high (almost at the collarbone). Real proportions put the
        # bust point at about 0.72 of standing height, level with our chest bone
        # (1.29): move the front of the chest down that much, fading out to the
        # waist and the collarbone, the back untouched.
        tor = dom == groups.index('torso')
        y, z = Q[:, 1], Q[:, 2]
        cand = tor & (y > 1.2) & (y < 1.5) & (np.abs(Q[:, 0]) > 0.03) & (np.abs(Q[:, 0]) < 0.15)
        apex = y[cand][np.argmin(z[cand])]
        D = apex - BUST_Y
        if D > 0.005:
            lo, hi = apex - 0.21, apex + 0.16
            t = np.where(y < apex, (y - lo) / (apex - lo), (hi - y) / (hi - apex))
            t = np.clip(t, 0, 1)
            bump = t * t * (3 - 2 * t)
            front = np.clip((0.03 - z) / 0.07, 0, 1)
            Q[:, 1] = np.where(tor, y - D * bump * front, y)
        print("  bust point", round(float(apex), 3), "->", BUST_Y)
    # The man's "Eyes" material is also used lower down (dark trims): only the head's are eyes.
    reg = np.where((reg == 1) & (Q[T].mean(1)[:, 1] < 1.5), 0, reg)
    jj, ww = [], []
    for w in Bw:
        o = np.argsort(-w)[:4]; s = w[o].sum()
        jj += [int(x) for x in o]; ww += [round(float(w[x] / s), 3) for x in o]
    print(sex, len(Q), 'verts', len(T), 'tris', 'height', round(Q[:, 1].max(), 3), 'head scale', round(hs, 3))
    return {"v": [round(float(x), 4) for x in Q.reshape(-1)], "i": [int(x) for x in T.reshape(-1)], "j": jj, "w": ww,
            "r": [int(x) for x in reg]}


res = {"bones": OUR, "m": build(sys.argv[1], "m"), "f": build(sys.argv[2], "f")}
open(__file__.rsplit('/', 2)[0] + '/assets/body/body.json', 'w').write(json.dumps(res, separators=(',', ':')))
