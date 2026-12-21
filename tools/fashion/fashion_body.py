#!/usr/bin/env python3
"""Untitled Needleworks pieces for the real (Medium+ graphics) body.

fashion_import.py builds each piece around the old box body (fashion/<id>.bin, still
used on Low). This script builds the same piece on the real low-poly body instead
(fashion/<id>.b2): the piece is the part of the body's own surface that the drawing
covers, lifted a few millimetres off the skin and skinned exactly like the body, so it
fits and bends with it. The drawing is projected on as before (front faces from the
front view, back from the back view, sides from the side view) using the same texture
(fashion/<id>.png); its transparent parts still cut the exact outline. Skirts and long
tops get a flared tube below the hips, shaped by the drawing's outline.

Each body point is first moved back to where the box body had it (arms 7 cm up, chest
heights stretched to the box chest, torso widths to the box widths), because the
drawings were made on the box body templates.

Output .b2: "WMG2", u32 vertex count, u32 index count, then per vertex
  pos xyz, normal xyz, uv (f32), bones u8 x4, weights f32 x4, then u32 indices.
Run from the repo root: python3 tools/fashion/fashion_body.py [ids...]
"""
import json, os, struct, sys, pathlib
import numpy as np
from scipy import ndimage

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import fashion_import as FI

ROOT = FI.ROOT
OUT = FI.OUT
PPM, GY, VIEW_X = FI.PPM, FI.GY, FI.VIEW_X
H = FI.H
BIAS = {"shoes": 0.004, "bottom": 0.006, "top": 0.011, "dress": 0.011, "outfit": 0.011, "hat": 0.032, "neck": 0.018, "wrist": 0.02}
OUR_POS = {"hips": (0, .95, 0), "spine": (0, 1.03, 0), "chest": (0, 1.29, 0), "head": (0, 1.61, 0),
           "ua_l": (-.3, 1.55, 0), "la_l": (-.3, 1.24, 0), "ua_r": (.3, 1.55, 0), "la_r": (.3, 1.24, 0),
           "th_l": (-.12, .95, 0), "sh_l": (-.12, .49, 0), "ft_l": (-.12, .05, 0),
           "th_r": (.12, .95, 0), "sh_r": (.12, .49, 0), "ft_r": (.12, .05, 0)}
KCH = 0.87
CHEST_Y = 1.29
# box y -> real y on her torso; same points as F_TORSO_Y in scripts/humanoid.gd
F_TORSO_Y = [(0.0, 0.0), (1.10, 1.10), (1.345, 1.22), (1.41, 1.30), (1.475, 1.38), (1.60, 1.54), (3.0, 2.94)]


def box_half(sex, y):
    """Half width / depth of the box torso at height y."""
    if y < 1.07:
        return 0.21 if sex == "m" else 0.23, 0.12
    if y < 1.30:
        return (0.22 if sex == "m" else 0.18), 0.125
    return (0.26 if sex == "m" else 0.23), 0.14


def load_body(sex):
    d = json.load(open(ROOT / "assets/body" / os.environ.get("BODY", "body.json")))
    b = d[sex]
    V = np.array(b["v"], float).reshape(-1, 3)
    I = np.array(b["i"], int).reshape(-1, 3)
    J = np.array(b["j"], int).reshape(-1, 4)
    W = np.array(b["w"], float).reshape(-1, 4)
    R = np.array(b["r"], int)
    global REST
    REST = b.get("rest")
    return d["bones"], V, I, J, W, R


REST = None
PARENT = {"hips": None, "spine": "hips", "chest": "spine", "head": "chest", "ua_l": "chest",
          "la_l": "ua_l", "ua_r": "chest", "la_r": "ua_r", "th_l": "hips", "sh_l": "th_l",
          "ft_l": "sh_l", "th_r": "hips", "sh_r": "th_r", "ft_r": "sh_r"}
OLD_OFF = {"hips": (0, .95, 0), "spine": (0, .08, 0), "chest": (0, .26, 0), "head": (0, .32, 0),
           "ua_l": (-.3, .26, 0), "la_l": (0, -.31, 0), "ua_r": (.3, .26, 0), "la_r": (0, -.31, 0),
           "th_l": (-.12, 0, 0), "sh_l": (0, -.46, 0), "ft_l": (0, -.44, 0), "th_r": (.12, 0, 0),
           "sh_r": (0, -.46, 0), "ft_r": (0, -.44, 0)}


def _glob(off):
    g = {}
    for b in OLD_OFF:
        p = PARENT[b]
        g[b] = np.array(off[b], float) + (g[p] if p else 0)
    return g


def to_box_rest(sex, bones, V, J):
    """MakeHuman bodies (own skeleton): limbs and head keep their place relative to
    their bone, moved onto the box people's bone; the torso's heights go back through
    the game's torso_y (scripts/humanoid.gd) and its widths to the box torso's."""
    new, old = _glob(REST), _glob(OLD_OFF)
    head_y = new["head"][1]
    names = [bones[j] for j in J[:, 0]]
    B = V.copy()
    for i, n in enumerate(names):
        if n not in ("hips", "spine", "chest"):
            B[i] = old[n] + (V[i] - new[n])
    head = np.array([n == "head" for n in names])
    if head.any():
        # the head: scaled up to the box head (0.28 wide), tops level, like before
        hv = V[head] - new["head"]
        up = hv[hv[:, 1] > 0.02]
        k = 0.28 / max(np.ptp(up[:, 0]), 1e-3)
        hb = old["head"] + hv * k
        hb[:, 1] += (old["head"][1] + 0.33) - hb[:, 1].max()
        B[head] = hb
    torso = np.array([n in ("hips", "spine", "chest") for n in names])
    # real y -> box y: inverse of torso_y
    yb = np.linspace(0.0, 2.2, 2201)
    ff = np.array([np.interp(y, [a for a, b in F_TORSO_Y], [b for a, b in F_TORSO_Y]) if sex == "f" else y for y in yb])
    ry = np.where(ff <= 0.95, ff, 0.95 + (ff - 0.95) * (head_y - 0.95) / 0.66)
    ys = V[:, 1]
    B[torso, 1] = np.interp(ys[torso], ry, yb)
    for k in np.unique(np.floor(B[torso, 1] / 0.02)):
        sel = torso & (np.floor(B[:, 1] / 0.02) == k)
        hw = np.abs(V[sel, 0]).max()
        zc = (V[sel, 2].max() + V[sel, 2].min()) / 2
        hd = np.abs(V[sel, 2] - zc).max()
        bx, bz = box_half(sex, (k + 0.5) * 0.02)
        B[sel, 0] = V[sel, 0] * (bx / max(hw, 1e-3))
        B[sel, 2] = (V[sel, 2] - zc) * (bz / max(hd, 1e-3))
    return B


def smooth_normals(V, I):
    N = np.zeros_like(V)
    # glTF counter-clockwise: outward = (b - a) x (c - a)
    fn = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]])
    for k in range(3):
        np.add.at(N, I[:, k], fn)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
    return N, fn


def to_box(sex, bones, V, J):
    """Where each body point was on the box body (for reading the drawing)."""
    B = V.copy()
    names = [bones[j] for j in J[:, 0]]
    torso = np.array([n in ("hips", "spine", "chest") for n in names])
    arm = np.array([n[:2] in ("ua", "la") for n in names])
    # torso widths per 2 cm slice
    ys = V[:, 1]
    for k in np.unique(np.floor(ys[torso] / 0.02)):
        sel = torso & (np.floor(ys / 0.02) == k)
        hw = np.abs(V[sel, 0]).max()
        hd = np.abs(V[sel, 2]).max()
        bx, bz = box_half(sex, (k + 0.5) * 0.02)
        B[sel, 0] = V[sel, 0] * (bx / max(hw, 1e-3))
        B[sel, 2] = V[sel, 2] * (bz / max(hd, 1e-3))
    head = np.array([n == "head" for n in names])
    if head.any():
        top = V[head, 1].max() - 1.61
        B[head, 1] = V[head, 1] - (top - 0.33)
    if sex == "f":
        # her real bust is lower than the box one (scripts/humanoid.gd F_TORSO_Y):
        # read the drawing at the box height that matches each real height
        up = torso & (ys > F_TORSO_Y[1][1])
        B[up, 1] = np.interp(ys[up], [b for a, b in F_TORSO_Y], [a for a, b in F_TORSO_Y])
    else:
        up = torso & (ys > CHEST_Y)
        B[up, 1] = CHEST_Y + (ys[up] - CHEST_Y) / KCH
    B[arm, 1] += 0.07
    return B


def sheet_px(view, p):
    x, y, z = p
    if view == "front":
        sx = VIEW_X["front"] - x * PPM
    elif view == "back":
        sx = VIEW_X["back"] + x * PPM
    else:
        sx = VIEW_X["side"] + z * PPM
    return sx, GY - y * PPM


def uv_of(view, p):
    sx, sy = sheet_px(view, p)
    return ((sx - 60) / 1500, (sy - 70) / 1200)


def hit(mask, view, p):
    sx, sy = sheet_px(view, p)
    ix, iy = int(round(sx)), int(round(sy))
    if 0 <= iy < mask.shape[0] and 0 <= ix < mask.shape[1]:
        x0 = VIEW_X[view] - 250
        if x0 <= ix < x0 + 500:
            return bool(mask[iy, ix])
    return False


def inside_pt(mask, view, p, tri_pts, c):
    """p if the drawing covers it there, else the nearest covered point on the way
    to the face's other corners or its middle (None if the face has none)."""
    if hit(mask, view, p):
        return p
    best = None
    for q in [c] + list(tri_pts):
        for k in np.linspace(0.1, 1.0, 10):
            r = p + (q - p) * k
            if hit(mask, view, r):
                if best is None or k < best[0]:
                    best = (k, r)
                break
    return None if best is None else best[1]


def _mix_w(wa, wb, k):
    """Blend two (bones, weights) sets: k of b."""
    acc = {}
    for (bs, ws), f in ((wa, 1.0 - k), (wb, k)):
        for b, w in zip(bs, ws):
            if w > 0:
                acc[b] = acc.get(b, 0.0) + w * f
    top = sorted(acc.items(), key=lambda x: -x[1])[:4]
    while len(top) < 4:
        top.append((0, 0.0))
    return ([int(b) for b, _ in top], [float(w) for _, w in top])


def clip_face(tri, ins, V, N, B, J, W, off):
    """The part of a body face inside the drawing, as triangles:
    [(points, normals, box points, (bones, weights) per corner)]."""
    corners = []
    for v in tri:
        corners.append((V[v], N[v], B[v], (J[v].tolist(), W[v].tolist())))
    inside = [ins(c[2]) for c in corners]
    if not any(inside):
        return []
    poly = []
    for i in range(3):
        a, b = corners[i], corners[(i + 1) % 3]
        ia, ib = inside[i], inside[(i + 1) % 3]
        if ia:
            poly.append(a)
        if ia != ib:
            lo, hi = 0.0, 1.0      # find where the edge leaves the drawing
            for _ in range(12):
                mid = (lo + hi) / 2
                pm = a[2] + (b[2] - a[2]) * mid
                if ins(pm) == ia:
                    lo = mid
                else:
                    hi = mid
            k = (lo + hi) / 2 if ia else (lo + hi) / 2
            k = lo if ia else hi
            n = a[1] + (b[1] - a[1]) * k
            n = n / max(np.linalg.norm(n), 1e-9)
            poly.append((a[0] + (b[0] - a[0]) * k, n, a[2] + (b[2] - a[2]) * k, _mix_w(a[3], b[3], k)))
    out = []
    for i in range(1, len(poly) - 1):
        q = [poly[0], poly[i], poly[i + 1]]
        out.append(([c[0] + c[1] * off for c in q], [c[1] for c in q], [c[2] for c in q], [c[3] for c in q]))
    return out


def build(item_id, it, bare):
    sex = "f" if it["body"] == "female" else "m"
    slot = it["slot"]
    img = FI.load(it["sheet"])
    m = FI.masks(img, bare[it["body"]], slot, bool(it.get("drop_grey", False)))
    md = ndimage.binary_dilation(m, iterations=6)
    bones, V, I, J, W, R = load_body(sex)
    N, FN = smooth_normals(V, I)
    B = to_box_rest(sex, bones, V, J) if REST else to_box(sex, bones, V, J)
    head = bones.index("head")
    off = BIAS.get(slot, 0.01)

    # Long garments (dresses, long tops): does the drawing cover the gap between the legs?
    hem_tube = None
    if slot in ("dress", "top"):
        ys = np.arange(0.95, 0.2, -0.01)
        low = None
        for y in ys:
            if hit(m, "front", (0.0, y, 0)) or hit(m, "back", (0.0, y, 0)):
                low = y
            else:
                break
        if low is not None and low < 0.84:
            hem_tube = low

    verts, norms, uvs, bns, wts, idx = [], [], [], [], [], []
    covered = []      # body faces fully under opaque cloth: the game leaves them out

    def add_tri(ps, ns, view, bw, solid=False):
        k0 = len(verts)
        for p, n, (b, w) in zip(ps, ns, bw):
            verts.append(p)
            norms.append(n)
            bns.append(b)
            wts.append(w)
        for p_box in view[1]:
            u, v = uv_of(view[0], p_box)
            uvs.append((u + 2.0 if solid else u, v))     # u + 2: all cloth (no see-through)
        idx.extend([k0, k0 + 2, k0 + 1])     # Godot: clockwise from outside

    for t, tri in enumerate(I):
        own = J[tri, 0]
        if slot == "hat":
            if not all(o == head for o in own):
                continue
        elif (own == head).sum() >= 2 and slot not in ("neck",):
            continue
        if R[t] == 1:
            continue
        if slot == "neck" and V[tri, 1].mean() > 1.57:
            continue      # a chain lies on the neck and chest, never the chin
        if R[t] == 2 and slot != "hat":
            continue
        c = B[tri].mean(0)
        n = FN[t]
        if hem_tube is not None and c[1] < 0.9 and all(bones[o][:2] in ("th", "sh") for o in own):
            continue      # inside the skirt tube
        if slot in ("top", "dress", "outfit", "bottom", "shoes"):
            # Clothes are read the way they are worn: on the torso, a point is
            # covered when the drawing covers that height a little inside the
            # body's outline (front or back by the way it faces), so the sides of
            # the body follow the hem, neckline and straps instead of the ragged
            # outer edge of the picture. Arms and legs: the front or back picture.
            view = "front" if n[2] < -0.45 else ("back" if n[2] > 0.45 else "side")
            tor = all(bones[J[v][0]] in ("hips", "spine", "chest") for v in tri)
            arm = any(bones[J[v][0]][:2] in ("ua", "la") for v in tri)
            if arm and (slot in ("bottom", "shoes") or V[tri, 1].min() < 1.0):
                continue      # hands (and arms hanging by trousers or a skirt) stay bare

            def cov(q, mk, view=view, tor=tor):
                if tor:
                    bx = box_half(sex, q[1])[0] * 0.8
                    qq = np.array([np.clip(q[0], -bx, bx), q[1], q[2]])
                    if view == "front":
                        return hit(mk, "front", qq)
                    if view == "back":
                        return hit(mk, "back", qq)
                    return hit(mk, "front", qq) or hit(mk, "back", qq)
                if view == "side":
                    return hit(mk, "front", q) or hit(mk, "back", q) or hit(mk, "side", q)
                return hit(mk, view, q)
            uv_view = view
            pts = [B[v] for v in tri] + [c]
            if tor:
                # the torso's sides read the front or back picture just inside its
                # edge (the side picture rarely matches the front one there)
                if uv_view == "side":
                    uv_view = "front" if c[2] < 0 else "back"
                tpts = []
                for q in pts:
                    bx = box_half(sex, q[1])[0] * 0.8
                    tpts.append(np.array([np.clip(q[0], -bx, bx), q[1], q[2]]))
            else:
                tpts = pts
            if all(cov(q, m) for q in pts):
                covered.append(int(t))
                snapped = [inside_pt(m, uv_view, q, tpts[:3], tpts[3]) for q in tpts[:3]]
                boxes = [q if q is not None else tpts[k] for k, q in enumerate(snapped)]
                add_tri([V[v] + N[v] * off for v in tri], [N[v] for v in tri], (uv_view, boxes),
                        [(J[v].tolist(), W[v].tolist()) for v in tri], True)
                continue
            for piece in clip_face(tri, lambda q: cov(q, md), V, N, B, J, W, off):
                pp, pn, pb, pw = piece
                if tor:
                    pb = [np.array([np.clip(q[0], -box_half(sex, q[1])[0] * 0.8, box_half(sex, q[1])[0] * 0.8), q[1], q[2]]) for q in pb]
                ctr = sum(pb) / 3.0
                pb = [q if hit(m, uv_view, q) else (inside_pt(m, uv_view, q, pb, ctr)) for q in pb]
                pb = [q if q is not None else ctr for q in pb]
                add_tri(pp, pn, (uv_view, pb), pw, True)
            continue
        if n[2] < -0.45:
            view, ok = "front", hit(md, "front", c)
        elif n[2] > 0.45:
            view, ok = "back", hit(md, "back", c)
        else:
            view = "side"
            ok = hit(md, "side", c) and (hit(md, "front", c) or hit(md, "back", c))
        if not ok:
            continue
        boxes = [B[v] for v in tri]
        solid = False
        if slot in ("top", "dress", "outfit", "bottom", "shoes"):
            # Clothes: the whole face is cloth. Corners past the drawing's edge read
            # the drawing just inside it, so edges follow the body's faces (no thin
            # torn-looking spikes with skin between them). Body faces fully under the
            # drawing are left out in the game (nothing can poke through).
            pts = boxes + [c]
            if view == "side":
                full = all(hit(m, "side", q) and (hit(m, "front", q) or hit(m, "back", q)) for q in pts)
            else:
                full = all(hit(m, view, q) for q in pts)
            if full:
                covered.append(int(t))
            else:
                # Cut the face along the drawing's edge (a clean hem / sleeve end
                # instead of a zigzag of whole faces).
                # (cut at the slightly grown outline, so thin gaps between real legs
                # and arms that the drawing doesn't quite reach stay covered)
                ins = (lambda q: hit(md, "side", q) and (hit(md, "front", q) or hit(md, "back", q))) if view == "side" else (lambda q: hit(md, view, q))
                for piece in clip_face(tri, ins, V, N, B, J, W, off):
                    pp, pn, pb, pw = piece
                    pb = [inside_pt(m, view, q, pb, sum(pb) / 3.0) if not hit(m, view, q) else q for q in pb]
                    if any(q is None for q in pb):
                        continue
                    add_tri(pp, pn, (view, pb), pw, True)
                continue
            snapped = [inside_pt(m, view, q, boxes, c) for q in boxes]
            if all(q is not None for q in snapped):
                boxes = snapped
                solid = True
        ps = [V[v] + N[v] * off for v in tri]
        ns = [N[v] for v in tri]
        bw = [(J[v].tolist(), W[v].tolist()) for v in tri]
        add_tri(ps, ns, (view, boxes), bw, solid)

    # Skirt tube from the waist (just above the crotch) to the drawn hem.
    if hem_tube is not None:
        hb, tl, tr = bones.index("hips"), bones.index("th_l"), bones.index("th_r")
        y_top = 0.93
        rings = np.linspace(y_top, hem_tube, 6)
        n_seg = 16
        P, Nn, Wt, Bx = [], [], [], []
        # Snug round the real hips at the top, out to the drawn hem width at the bottom,
        # in a smooth A-line (the drawing's box-body outline is too square to copy).
        not_arm = np.array([bones[j][:2] not in ("ua", "la") for j in J[:, 0]])
        band = V[(np.abs(V[:, 1] - y_top) < 0.02) & not_arm]
        top_w = float(np.abs(band[:, 0]).max()) + 0.012 if len(band) else 0.18
        top_d = float(np.abs(band[:, 2]).max()) + 0.012 if len(band) else 0.13
        legs = V[(V[:, 1] < y_top) & (V[:, 1] > hem_tube) & not_arm]
        if len(legs):
            top_w = max(top_w, float(np.abs(legs[:, 0]).max()) + 0.015)
            top_d = max(top_d, float(np.abs(legs[:, 2]).max()) + 0.02)
        hem_w = 0.0
        for x in np.arange(0.0, 0.45, 0.005):
            if hit(m, "front", (x, hem_tube + 0.02, 0)) or hit(m, "front", (-x, hem_tube + 0.02, 0)):
                hem_w = x
        hem_w = float(np.clip(hem_w * 0.85, top_w + 0.02, top_w + 0.12))
        def drawn_w(y):
            w_ = 0.0
            for x in np.arange(0.0, 0.45, 0.005):
                if hit(m, "front", (x, y, 0)) or hit(m, "front", (-x, y, 0)):
                    w_ = x
            return max(w_, 0.05)
        for r, y in enumerate(rings):
            t0 = r / (len(rings) - 1)
            hw = top_w + (hem_w - top_w) * (t0 ** 0.8)
            hd = top_d + (hem_w - top_w) * 0.7 * (t0 ** 0.8)
            # read the drawing inside its own outline at this height
            kx = 0.9 * drawn_w(min(y, rings[0]) if r else y + 0.01) / hw
            ky = y if r < len(rings) - 1 else y + 0.012
            row, nrow, wrow, brow = [], [], [], []
            t = r / (len(rings) - 1)
            for i in range(n_seg):
                a = 2 * np.pi * i / n_seg
                x, z = np.cos(a), np.sin(a)
                p = np.array([x * hw, y, z * hd])
                row.append(p)
                nrow.append(np.array([x, 0.2, z * 1.4]) / np.linalg.norm([x, 0.2, z * 1.4]))
                leg = min(0.7, max(0.0, (t - 0.15) * 0.9))
                side = -x
                wrow.append(([hb, tl, tr, 0], [1 - leg, leg * (0.5 + 0.5 * side), leg * (0.5 - 0.5 * side), 0.0]))
                brow.append(np.array([p[0] * kx, ky, p[2] * kx]))
            P.append(row); Nn.append(nrow); Wt.append(wrow); Bx.append(brow)
        for r in range(len(rings) - 1):
            for i in range(n_seg):
                j = (i + 1) % n_seg
                for q in ((r, i), (r + 1, i), (r + 1, j)), ((r, i), (r + 1, j), (r, j)):
                    pts = [P[a][b] for a, b in q]
                    mid = sum(pts) / 3.0
                    view = "front" if mid[2] < -0.07 else ("back" if mid[2] > 0.07 else "side")
                    # outward winding (glTF style, flipped on write)
                    nrm = np.cross(pts[1] - pts[0], pts[2] - pts[0])
                    qq = list(q)
                    if np.dot(nrm, np.array([mid[0], 0, mid[2]])) < 0:
                        qq = [qq[0], qq[2], qq[1]]
                    add_tri([P[a][b] for a, b in qq], [Nn[a][b] for a, b in qq], (view, [Bx[a][b] for a, b in qq]),
                            [Wt[a][b] for a, b in qq])

    lo = os.environ.get("BODY", "body.json") != "body.json"
    if not lo:          # the piece itself comes from the full body; the low one only lists its covered faces
        with open(OUT / f"{item_id}.b2", "wb") as f:
            f.write(b"WMG2")
            f.write(struct.pack("<II", len(verts), len(idx)))
            for p, n, t, b, w in zip(verts, norms, uvs, bns, wts):
                f.write(struct.pack("<8f", *p, *n, *t))
                f.write(struct.pack("<4B", *[int(x) for x in b]))
                ws = np.array(w, float)
                ws = ws / max(ws.sum(), 1e-9)
                f.write(struct.pack("<4f", *ws))
            f.write(struct.pack(f"<{len(idx)}I", *idx))
    with open(OUT / (f"{item_id}.cov_lo.json" if lo else f"{item_id}.cov.json"), "w") as f:
        json.dump(covered, f)
    return len(verts), len(idx) // 3, hem_tube


def main():
    only = sys.argv[1:]
    bare = FI.bare_bodies()
    for item_id, it in FI.ITEMS.items():
        if only and item_id not in only:
            continue
        nv, nt, hem = build(item_id, it, bare)
        print(f"{item_id:20s} {nv:6d} verts {nt:6d} tris  skirt to {hem}")


if __name__ == "__main__":
    main()
