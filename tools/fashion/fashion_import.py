#!/usr/bin/env python3
"""Turns Vikas's Untitled Needleworks design sheets (docs/fashion/designs/*.jpg,
drawn on the body templates) into game clothes: fashion/<id>.png + fashion/<id>.bin.

How it works
  1. Each sheet is scaled to the template size (1580 x 1310). The bare body is the
     per-pixel median of all sheets of that body (male / female), so whatever template
     version was drawn on, the garment is "what differs from the bare body".
  2. Front, back and side masks are cut out (thin outlines removed).
  3. The 3D shape is the "visual hull": a 2 cm voxel is cloth if the front/back view AND
     the side view both show cloth there. Blocky, like the game's bodies.
  4. Every outside face of that shape is textured by projecting the drawing straight on
     (front faces <- front view, back <- back view, sides <- side view). Where the drawing
     shows no cloth the texture is transparent, so open backs, necklines and outlines
     look exactly as drawn.
  5. Each voxel moves with the bone of the body box it sits in (or the nearest one;
     skirts between the legs go with the hips).
Output .bin: "WMG1", u32 vertex count, u32 index count, then per vertex
  pos xyz, normal xyz, uv (f32), bone (u8 x4 padded), then u32 indices.
Run from the repo root: python3 tools/fashion/fashion_import.py   (needs numpy, scipy, pillow)
"""
import json, struct, sys, pathlib, colorsys
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHEETS = ROOT / "docs/fashion/designs"
OUT = ROOT / "fashion"
W, H = 1580, 1310
PPM = 1200 / 2.2                    # sheet pixels per metre
GY = 1200 - 0.1 * PPM + 70          # sheet y of the ground
VIEW_X = {"front": 310, "back": 810, "side": 1310}
VOX = 0.02
BONES = ["hips", "spine", "chest", "head", "ua_l", "la_l", "ua_r", "la_r", "th_l", "sh_l", "ft_l", "th_r", "sh_r", "ft_r"]
ATLAS_SCALE = 0.6                   # 1500 x 1200 sheet area -> 900 x 720 texture

# id: (sheet, slot). Slots: top, bottom, dress, shoes, hat, neck, wrist, outfit.
ITEMS = json.load(open(ROOT / "tools/fashion/items.json"))


def load(name):
    im = Image.open(SHEETS / f"{name}.jpg").convert("RGB").resize((W, H), Image.LANCZOS)
    a = np.asarray(im).astype(np.int16)
    if ITEMS.get(name, {}).get("drop_grey", False):
        a = thicken_strings(a)
    return a


def thicken_strings(a):
    # Thin coloured strings (straps, ties) on a grey body would be lost as
    # specks: paint the grey right next to coloured cloth with that cloth's
    # colour, so strings come out a few pixels wide.
    mn, mx = a.min(2), a.max(2)
    coloured = (mx - mn) >= 40
    grey = ((mx - mn) < 26) & (mx > 70) & (mn < 215)
    dist, (iy, ix) = ndimage.distance_transform_edt(~coloured, return_indices=True)
    near = grey & (dist <= 3.0)
    out = a.copy()
    out[near] = a[iy[near], ix[near]]
    return out


CLOSE_BARE = {}
SEX_OF = {}


def _sex_of(tmpl):
    return SEX_OF.get(int(tmpl.sum() % 1000003), "male")


def bare_bodies():
    out = {}
    for g in ("male", "female"):
        stack = [load(i["sheet"]) for i in ITEMS.values() if i["body"] == g and not i.get("v2")]
        if stack:
            out[g] = np.median(np.stack(stack), axis=0).astype(np.int16)
        # v2 sheets (MakeHuman bodies, tools/fashion/v2_normalize.py) are drawn on the v2 template
        t = Image.open(ROOT / f"docs/fashion/v2/{g}_template.png").convert("RGB").resize((W, H), Image.LANCZOS)
        out[g + "_v2"] = np.asarray(t).astype(np.int16)
        SEX_OF[int(out[g + "_v2"].sum() % 1000003)] = g
        close = [k for k, i in ITEMS.items() if i["body"] == g and i.get("v2") and i["slot"] in ("face", "ears", "neck")
                 and (ROOT / "docs/fashion/designs_v2" / f"{k}.jpg").exists() and k not in ("f_necklace", "m_chain")]
        if len(close) >= 3:
            CLOSE_BARE[int(out[g + "_v2"].sum() % 1000003)] = np.median(np.stack([load(k) for k in close]), axis=0).astype(np.int16)
    return out


def masks(img, bare, slot, drop_grey=False):
    d = np.abs(img - bare).sum(2)
    m = d > 70
    # Pale colours over the grey body (pastel pink, cream, light blue) differ more in
    # colour than in brightness: any clearly coloured pixel over neutral body is cloth.
    chroma = img.max(2) - img.min(2)
    bchroma = bare.max(2) - bare.min(2)
    m |= (chroma > 20) & (bchroma < 24) & (d > 30)
    # The page background (white + grid lines) reachable from the edge is never cloth,
    # even where a different template version left white where the median has body.
    mn, mx = img.min(2), img.max(2)
    r, g, b = img[..., 0], img[..., 1], img[..., 2]
    white = (mn > 236) & (mx - mn < 18)
    grid = (mn > 165) & (b >= g) & (g >= r - 4) & (b - r > 6) & (b - r < 70)
    bgc = white | grid
    lab, _ = ndimage.label(bgc)
    bg = np.isin(lab, np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])))
    bg &= lab > 0
    m &= ~bg
    # Bare-body grey where the median shows page: another template version, not cloth.
    bmn, bmx = bare.min(2), bare.max(2)
    bare_page = (bmn > 200) & (bmx - bmn < 60)
    bare_grey = (bmx - bmn < 26) & (bmn > 95) & (bmx < 200)
    body_grey = (mx - mn < 22) & (mn > 105) & (mx < 190)
    # Bare-body grey over page or over a differently shaded template: not cloth.
    m &= ~((bare_page | bare_grey) & body_grey)
    if drop_grey:
        # Pieces with little cloth (string bikinis): any neutral grey is drawn
        # body shading (curves, skin seen through bows), never cloth.
        m &= ~((mx - mn < 26) & (mx > 70) & (mn < 215))
    m = ndimage.binary_opening(m, structure=np.ones((3, 3)), iterations=1)
    m = ndimage.binary_closing(m, structure=np.ones((5, 5)), iterations=1)
    # Small specks (jpeg noise, grid lines) out.
    # Specks and thin leftover outlines (template versions differ by a line) out:
    # keep parts that are big enough and at least ~5 px thick somewhere.
    lab, n = ndimage.label(m)
    if n:
        sizes = ndimage.sum(m, lab, range(1, n + 1))
        thick = ndimage.maximum(ndimage.distance_transform_edt(m), lab, range(1, n + 1))
        keep = np.where((sizes >= (6 if jewel else 60)) & (thick >= (1.0 if jewel else 2.4)))[0] + 1
        m = np.isin(lab, keep)
    yy = (GY - np.arange(H))[:, None] / PPM
    if slot != "hat":
        m &= np.broadcast_to(yy < 1.64, m.shape)       # never the head, except caps
    else:
        m &= np.broadcast_to(yy > 1.6, m.shape)
    m[:70] = False
    m[1272:] = False
    if pale:
        # keep the white piece's own folds (filled above) but only inside its own
        # outline as the ordinary rule sees it: not light arm edges beside it
        m0 = masks_v2(img, tmpl, slot, drop_grey, light_body, False)
        region = ndimage.binary_fill_holes(ndimage.binary_closing(m0, structure=np.ones((31, 31))))
        m &= region
        # its grey-shaded side panels can read as body on one side only (next to a
        # label, say): the front and back are symmetric, so each half also takes
        # the mirror of the other half's outline
        for vw in ("front", "back"):
            c = VIEW_X[vw]
            sub = m[:, c - 240:c + 241]
            m[:, c - 240:c + 241] = sub | (sub[:, ::-1] & ~bg[:, c - 240:c + 241])
            # then out to its drawn outline: the grey side panels up to the dark
            # line that separates the piece from the arm
            for y_ in range(H):
                xs_ = np.nonzero(m[y_, c - 240:c + 241])[0]
                if len(xs_) < 2:
                    continue
                for x_start, step in ((c - 240 + xs_[0], -1), (c - 240 + xs_[-1], 1)):
                    x_ = x_start + step
                    for _ in range(28):
                        if bg[y_, x_] or lum[y_, x_] < 105 or (tbody[y_, x_] and diff[y_, x_] < 30):
                            break
                        m[y_, x_] = True
                        x_ += step
    return m


def masks_v2(img, tmpl, slot, drop_grey=False, light_body=False, pale=False):
    """Cloth on a v2 sheet (drawn over the v2 template's cool grey body): whatever is
    neither page nor that grey body. Pale warm colours (cream, sand, blush) are cloth
    because the body grey is always slightly blue; dark greys are cloth where they are
    much darker than the template body there."""
    r, g, b = img[..., 0], img[..., 1], img[..., 2]
    mn, mx = img.min(2), img.max(2)
    lum = img.mean(2)
    white = (mn > 236) & (mx - mn < 18)
    if slot == "shoes":
        white = (mn > 248) & (mx - mn < 10)   # white sneakers are a little greyer than the page
    grid = (mn > 165) & (b >= g) & (g >= r - 4) & (b - r > 6) & (b - r < 70)
    lab, _ = ndimage.label(white | grid)
    bg = np.isin(lab, np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) & (lab > 0)
    cool = (b - r >= 3) & (b - r <= 24) & (mx - mn <= 26) & (g >= r - 2) & (g <= b + 2)
    cb = cool & (lum > 70) & (lum < 228)
    tmn, tmx = tmpl.min(2), tmpl.max(2)
    tbody = ~((tmn > 230) & (tmx - tmn < 30))
    diff = np.abs(img - tmpl).sum(2)
    if slot in ("face", "ears", "neck") and CLOSE_BARE.get(int(tmpl.sum() % 1000003)) is not None:
        # head close-ups: the bare body is the median of that body's close-up sheets
        # (each piece sits somewhere else), so anything that differs is the piece
        bare_c = CLOSE_BARE[int(tmpl.sum() % 1000003)]
        dc = np.abs(img - bare_c).sum(2)
        body = (dc < 55) | (cb & ~tbody & (dc < 90))
    elif slot == "back":
        body = cb & tbody & (diff < 60)
        body |= ndimage.binary_dilation(tbody, iterations=4) & ~ndimage.binary_erosion(tbody, iterations=4) & (diff < 140)
    elif pale:
        # a white piece: its blue-grey folds are much lighter than the grey body
        # drawn under them, so only what matches the bare template there is body
        body = cb & ((diff < 70) | ~tbody)
    else:
        body = cb & ((diff < 90) | ~tbody | ((lum > 95) & ((lum < 200) | (b - r >= 11))))
    if light_body:
        # a sheet redrawn on a paler, near-white body: any neutral light pixel is body
        body |= (mx - mn <= 24) & (lum > 110) & (b - r >= -8)
    # Light neutral pixels are cloth only in real patches (a white tee, a cream
    # top): the thin pale halos the drawing has along every edge are not.
    light = (mx - mn <= 22) & (lum >= 195) & ~(cb & (b - r >= 11))
    thick = ndimage.binary_dilation(ndimage.binary_opening(light, structure=np.ones((7, 7))), iterations=3) & light
    body |= light & ~thick
    # page white shut in by the arms (between arm and side) where the template
    # body has no skin either: page, not a white piece
    m = ~bg & ~body & ~(white & ~tbody)
    if drop_grey:
        m &= ~((mx - mn < 26) & (mx > 70) & (mn < 215))
    jewel = slot in ("face", "ears", "neck")
    if jewel:
        # jewellery and frames are busy (links, facets, rims); a smooth patch that
        # merely differs in shading between two sheets is body
        lf = lum.astype(float)
        mu = ndimage.uniform_filter(lf, 5)
        sd = np.sqrt(np.maximum(ndimage.uniform_filter(lf * lf, 5) - mu * mu, 0))
        m &= ndimage.binary_dilation(sd > 10, iterations=2)
        m &= ~(grid | ((mn > 222) & (mx - mn < 22)))     # stray grid lines and page, lens glare
        m = ndimage.binary_closing(m, structure=np.ones((3, 3)), iterations=1)
    else:
        m = ndimage.binary_opening(m, structure=np.ones((3, 3)), iterations=1)
        m = ndimage.binary_closing(m, structure=np.ones((5, 5)), iterations=1)
    # pale shading inside a white or cream piece (bluish folds) is still cloth:
    # light holes shut in by cloth are filled; darker ones (a keyhole showing
    # skin) stay open
    holes = ndimage.binary_fill_holes(m) & ~m & (not jewel)
    lo = 150 if pale else 190      # white pieces have blue-grey folds
    m |= holes & (lum >= lo) & ~bg
    if pale:
        # a white piece's folds are lighter than the body: what it shuts in is
        # cloth, except bare body seen through an opening (a V neck)
        m |= holes & ~bg & ~(cb & tbody & (diff < 45))
    # (and thin pale folds reaching its edge)
    if not jewel:
        m |= ndimage.binary_closing(m, structure=np.ones((15, 15))) & ~m & (lum >= lo - 2) & ~bg & ~(pale & cb & tbody & (diff < 45))
    lab, n = ndimage.label(m)
    if n:
        sizes = ndimage.sum(m, lab, range(1, n + 1))
        thick = ndimage.maximum(ndimage.distance_transform_edt(m), lab, range(1, n + 1))
        keep = np.where((sizes >= (6 if jewel else 60)) & (thick >= (1.0 if jewel else 2.4)))[0] + 1
        m = np.isin(lab, keep)
    yy = (GY - np.arange(H))[:, None] / PPM
    if slot == "hat":
        m &= np.broadcast_to(yy > 1.6, m.shape)
    elif slot == "face":
        m &= np.broadcast_to((yy > 1.5) & (yy < 1.8), m.shape)
    elif slot == "ears":
        m &= np.broadcast_to((yy > 1.35) & (yy < 1.75), m.shape)
        # only beside the head (front/back) and round the ear (side)
        xx = np.arange(W)[None, :]
        near = np.zeros_like(m)
        for vw in ("front", "back"):
            d_ = np.abs(xx - VIEW_X[vw]) / PPM
            near |= np.broadcast_to((d_ > 0.055) & (d_ < 0.16) & (np.abs(xx - VIEW_X[vw]) < 250), m.shape)
        zz = (xx - VIEW_X["side"]) / PPM
        near |= np.broadcast_to((zz > -0.05) & (zz < 0.09), m.shape)
        m &= near
    elif slot == "neck" and CLOSE_BARE:
        m &= np.broadcast_to((yy > 1.18) & (yy < (1.50 if _sex_of(tmpl) == "female" else 1.55)), m.shape)
        # round the neck and down the middle of the chest, not the arm edges
        xx = np.arange(W)[None, :]
        keep = np.zeros_like(m)
        for vw in ("front", "back"):
            keep |= np.broadcast_to(np.abs(xx - VIEW_X[vw]) < 0.115 * PPM, m.shape)
        zz = (xx - VIEW_X["side"]) / PPM
        keep |= np.broadcast_to((zz > -0.2) & (zz < 0.12), m.shape)
        m &= keep
    elif slot != "back":
        m &= np.broadcast_to(yy < 1.64, m.shape)
    if slot == "shoes":
        m &= np.broadcast_to((yy < 0.2) & (yy > -0.01), m.shape)
    if jewel:
        # per picture, only the piece itself: its big parts, not loose specks
        for vw in ("front", "back", "side"):
            x0_ = VIEW_X[vw] - 250
            sub = m[:, x0_:x0_ + 500].copy()
            lab_, n_ = ndimage.label(ndimage.binary_dilation(sub, iterations=3))
            if n_ > 1:
                sz_ = ndimage.sum(sub, lab_, range(1, n_ + 1))
                m[:, x0_:x0_ + 500] = sub & np.isin(lab_, np.where(sz_ >= 0.2 * sz_.max())[0] + 1)
    m[:70] = False
    m[1272:] = False
    if pale:
        # keep the white piece's own folds (filled above) but only inside its own
        # outline as the ordinary rule sees it: not light arm edges beside it
        m0 = masks_v2(img, tmpl, slot, drop_grey, light_body, False)
        region = ndimage.binary_fill_holes(ndimage.binary_closing(m0, structure=np.ones((31, 31))))
        m &= region
        # its grey-shaded side panels can read as body on one side only (next to a
        # label, say): the front and back are symmetric, so each half also takes
        # the mirror of the other half's outline
        for vw in ("front", "back"):
            c = VIEW_X[vw]
            sub = m[:, c - 240:c + 241]
            m[:, c - 240:c + 241] = sub | (sub[:, ::-1] & ~bg[:, c - 240:c + 241])
            # then out to its drawn outline: the grey side panels up to the dark
            # line that separates the piece from the arm
            for y_ in range(H):
                xs_ = np.nonzero(m[y_, c - 240:c + 241])[0]
                if len(xs_) < 2:
                    continue
                for x_start, step in ((c - 240 + xs_[0], -1), (c - 240 + xs_[-1], 1)):
                    x_ = x_start + step
                    for _ in range(28):
                        if bg[y_, x_] or lum[y_, x_] < 105 or (tbody[y_, x_] and diff[y_, x_] < 30):
                            break
                        m[y_, x_] = True
                        x_ += step
    return m


def any_masks(img, bare, it):
    if it.get("v2"):
        return masks_v2(img, bare[it["body"] + "_v2"], it["slot"], bool(it.get("drop_grey", False)), bool(it.get("light_body", False)), bool(it.get("pale", False)))
    return masks(img, bare[it["body"]], it["slot"], bool(it.get("drop_grey", False)))


def view_mask(m, view):
    x0 = VIEW_X[view] - 250
    return m[:, x0:x0 + 500]


def boxes_for(body):
    B = json.load(open(ROOT / "tools/fashion/body_boxes.json"))[body]
    return [(BONES.index(b["bone"]), np.array(b["c"]), np.array(b["s"])) for b in B]


def build(item_id, it, bare):
    img = load(it["sheet"])
    m = any_masks(img, bare, it)
    xs = np.arange(-0.6, 0.6, VOX) + VOX / 2
    ys = np.arange(-0.04, 2.12, VOX) + VOX / 2
    zs = np.arange(-0.4, 0.4, VOX) + VOX / 2

    def cell_any(mask, cx, u_of, ys_):
        """For each (u, y) voxel cell: does any masked pixel fall in it?"""
        out = np.zeros((len(cx), len(ys_)), bool)
        for i, c in enumerate(cx):
            u0, u1 = sorted((u_of(c - VOX / 2), u_of(c + VOX / 2)))
            u0, u1 = int(np.floor(u0)), int(np.ceil(u1))
            if u1 <= 0 or u0 >= mask.shape[1]:
                continue
            col = mask[:, max(0, u0):min(mask.shape[1], u1)].any(1)
            for j, y in enumerate(ys_):
                v0, v1 = int(np.floor(GY - (y + VOX / 2) * PPM)), int(np.ceil(GY - (y - VOX / 2) * PPM))
                out[i, j] = col[max(0, v0):min(H, v1)].any()
        return out

    def panel(view):
        p = np.zeros_like(m)
        x0 = VIEW_X[view] - 250
        p[:, x0:x0 + 500] = m[:, x0:x0 + 500]
        return p
    F = cell_any(panel("front"), xs, lambda x: VIEW_X["front"] - x * PPM, ys)
    Bk = cell_any(panel("back"), xs, lambda x: VIEW_X["back"] + x * PPM, ys)
    S = cell_any(panel("side"), zs, lambda z: VIEW_X["side"] + z * PPM, ys)
    # Side view: arms hide the torso, so fill each row of the side silhouette.
    Sf = S.copy()
    for j in range(len(ys)):
        k = np.where(S[:, j])[0]
        if len(k):
            Sf[k.min():k.max() + 1, j] = True
    FB = F | Bk
    occ = FB[:, :, None] & Sf.T[None, :, :]          # [x, y, z]
    if not occ.any():
        print(f"{item_id}: nothing found on the sheet")
        return None

    # Bones: the body box a voxel is inside, else the nearest; legs' outside -> hips.
    boxes = boxes_for(it["body"])
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    P = np.stack([X, Y, Z], -1)
    best = np.full(occ.shape, 1e9)
    bone = np.zeros(occ.shape, np.int8)
    for bi, c, s in boxes:
        d = np.maximum(np.abs(P - c) - s / 2, 0)
        dist = np.sqrt((d ** 2).sum(-1))
        better = dist < best - 1e-6
        best[better] = dist[better]
        bone[better] = bi
    # Arms vs body where they touch (below the shoulders): a voxel next to an arm
    # goes with the arm only if this piece has a sleeve at that height (cuffs of a
    # long sleeve), otherwise with the body (a kurti's sides).
    for side, ua, la in ((-1, "ua_l", "la_l"), (1, "ua_r", "la_r")):
        ia = int(np.argmin(np.abs(xs - side * 0.3)))
        sleeve = FB[ia, :]                                  # per y
        arm_d = np.full(occ.shape, 1e9)
        for bi, c, s_ in boxes:
            if BONES[bi] in (ua, la):
                d = np.maximum(np.abs(P - c) - s_ / 2, 0)
                arm_d = np.minimum(arm_d, np.sqrt((d ** 2).sum(-1)))
        near = (arm_d < 0.03) & (np.sign(X) == side) & (np.abs(X) > 0.2) & (Y < 1.3)
        # No body part of the piece at this height (a cropped top above a cuff): every
        # voxel beside the body there belongs to the sleeve.
        body_here = FB[np.argmin(np.abs(xs)), :] | FB[np.argmin(np.abs(xs - 0.1)), :] | FB[np.argmin(np.abs(xs + 0.1)), :]
        near |= (np.sign(X) == side) & (np.abs(X) > 0.1) & (Y < 1.3) & (Y > 0.8) & ~body_here[None, :, None] & sleeve[None, :, None]
        # A sleeve is a sleeve all the way in to the arm's inner edge: it swings
        # with the arm, never leaves a strip behind on the body.
        near |= (np.sign(X) == side) & (np.abs(X) >= 0.235) & (Y > 0.85) & (Y < 1.62)
        with_sleeve = near & sleeve[None, :, None]
        bone[with_sleeve] = np.where(Y[with_sleeve] > 1.26, BONES.index(ua), BONES.index(la))
        torso_side = near & ~sleeve[None, :, None] & (Y < 1.3)
        bone[torso_side & (Y > 1.02)] = BONES.index("spine")
        bone[torso_side & (Y <= 1.02)] = BONES.index("hips")
    legs = np.isin(bone, [BONES.index(b) for b in ("th_l", "th_r", "sh_l", "sh_r")])
    bone[legs & (best > 0.025)] = BONES.index("hips")
    if it["slot"] in ("dress",):
        # A skirt swings as one piece with the hips, not split per leg.
        skirt = legs & (Y > it.get("skirt_from", 0.0)) & (best > 0.0)
        bone[skirt] = BONES.index("hips")

    # Texture atlas: the three views side by side, alpha = cloth.
    rgba = np.zeros((1200, 1500, 4), np.uint8)
    rgba[:, :, :3] = img[70:1270, 60:1560].clip(0, 255)
    alpha = m[70:1270, 60:1560]
    # Side view: where the arm hides cloth, spread the nearest cloth colour sideways.
    side = slice(1000, 1500)
    sa = alpha[:, side]
    if sa.any():
        idx = ndimage.distance_transform_edt(~sa, return_distances=False, return_indices=True)
        filled = rgba[:, side, :3][idx[0], idx[1]]
        rgba[:, side, :3] = np.where(sa[..., None], rgba[:, side, :3], filled)
    # The 3D shape is built from 2 cm voxels, so its faces can reach up to one
    # voxel past the drawn outline; the shader cuts away texels outside the
    # cloth, which left notches and see-through slits at edges and corners.
    # The texture's cloth area is grown by one voxel so every face is covered.
    grow = int(np.ceil(VOX * PPM)) + 1
    fine = it.get("v2") and (it["slot"] in ("face", "ears", "neck", "wrist", "back") or it.get("drop_grey"))
    if fine:
        grow = 1      # jewellery, frames, straps: thin, and their meshes follow the drawing
    elif it.get("pale"):
        grow *= 2     # white pieces: their light edges must never be cut into slits
    rgba[:, :, 3] = ndimage.binary_dilation(alpha, iterations=grow) * 255
    # Bleed colour into transparent pixels so filtering never darkens edges.
    # Colours come from a few pixels inside the outline: the drawn edge itself
    # is a light/dark outline that streaked when stretched over edge faces.
    a2 = ndimage.binary_erosion(alpha, iterations=4) if not fine else alpha.copy()
    if not a2.any():
        a2 = alpha.copy()
    idx = ndimage.distance_transform_edt(~a2, return_distances=False, return_indices=True)
    rgba[:, :, :3] = rgba[:, :, :3][idx[0], idx[1]]
    tex = Image.fromarray(rgba, "RGBA").resize((int(1500 * ATLAS_SCALE), int(1200 * ATLAS_SCALE)), Image.LANCZOS)
    # Keep alpha crisp after resizing.
    ta = np.asarray(tex).copy()
    ta[:, :, 3] = np.where(ta[:, :, 3] > 127, 255, 0)
    tex = Image.fromarray(ta, "RGBA")
    OUT.mkdir(exist_ok=True)
    tex.save(OUT / f"{item_id}.png")

    def uv(face, p):
        x, y, z = p
        if face in ("-z", "+y", "-y"):
            sx = VIEW_X["front"] - x * PPM
        elif face == "+z":
            sx = VIEW_X["back"] + x * PPM
        else:
            sx = VIEW_X["side"] + z * PPM
        sy = GY - y * PPM
        return ((sx - 60) / 1500, (sy - 70) / 1200)

    # Greedy-merged faces, per direction, per bone.
    verts, norms, uvs, bns, idxs = [], [], [], [], []
    nx, ny, nz = occ.shape
    pad = np.pad(occ, 1)
    dirs = {"-x": (0, -1), "+x": (0, 1), "-y": (1, -1), "+y": (1, 1), "-z": (2, -1), "+z": (2, 1)}
    origin = np.array([xs[0], ys[0], zs[0]]) - VOX / 2

    def emit(only, bone_of):
        for face, (ax, sg) in dirs.items():
            sh = [0, 0, 0]
            sh[ax] = sg
            nb = pad[1 + sh[0]:1 + sh[0] + nx, 1 + sh[1]:1 + sh[1] + ny, 1 + sh[2]:1 + sh[2] + nz]
            exposed = occ & ~nb & only
            a1, a2_ = [a for a in range(3) if a != ax]
            for s in range(occ.shape[ax]):
                sl = [slice(None)] * 3
                sl[ax] = s
                e = exposed[tuple(sl)].copy()
                if not e.any():
                    continue
                b = bone_of[tuple(sl)]
                done = np.zeros_like(e)
                for i in range(e.shape[0]):
                    for j in range(e.shape[1]):
                        if not e[i, j] or done[i, j]:
                            continue
                        bb = b[i, j]
                        w = 1
                        while j + w < e.shape[1] and e[i, j + w] and not done[i, j + w] and b[i, j + w] == bb:
                            w += 1
                        h = 1
                        while i + h < e.shape[0] and all(e[i + h, j + k] and not done[i + h, j + k] and b[i + h, j + k] == bb for k in range(w)):
                            h += 1
                        done[i:i + h, j:j + w] = True
                        base = [0, 0, 0]
                        base[ax] = s + (1 if sg > 0 else 0)
                        corners = []
                        for di, dj in ((0, 0), (h, 0), (h, w), (0, w)):
                            c = list(base)
                            c[a1] = i + di
                            c[a2_] = j + dj
                            corners.append(origin + np.array(c) * VOX)
                        # Grow each patch 1.5 mm in its own plane: neighbours overlap a hair,
                        # so no pixel-thin crack ever shows what's underneath.
                        eps = 0.0015
                        cen = sum(corners) / 4.0
                        for q in range(4):
                            for a_ in (a1, a2_):
                                corners[q][a_] += eps * np.sign(corners[q][a_] - cen[a_])
                        n = np.zeros(3)
                        n[ax] = sg
                        if np.dot(np.cross(corners[1] - corners[0], corners[2] - corners[0]), n) < 0:
                            corners = corners[::-1]
                        k0 = len(verts)
                        for c in corners:
                            cu = c.copy()
                            if face == "+y":
                                cu[1] -= VOX * 0.5
                            elif face == "-y":
                                cu[1] += VOX * 0.5
                            verts.append(c)
                            norms.append(n)
                            uvs.append(uv(face, cu))
                            bns.append(bb)
                        idxs.extend([k0, k0 + 2, k0 + 1, k0, k0 + 3, k0 + 2])

    emit(np.ones_like(occ), bone)
    # Joints: a band of cloth on each side of an elbow / knee / hip is drawn twice,
    # once on each bone, so bending never opens a gap (the copies are identical
    # where they overlap, so nothing flickers).
    for up, lo, yj in (("ua_l", "la_l", 1.26), ("ua_r", "la_r", 1.26), ("th_l", "sh_l", 0.49), ("th_r", "sh_r", 0.49),
                       ("hips", "th_l", 0.86), ("hips", "th_r", 0.86)):
        iu, il = BONES.index(up), BONES.index(lo)
        band_u = (bone == iu) & (Y > yj - 0.0) & (Y < yj + 0.07)
        if up == "hips":
            band_u &= (X < 0) if lo.endswith("_l") else (X > 0)
        band_l = (bone == il) & (Y < yj + 0.0) & (Y > yj - 0.07)
        if band_u.any():
            emit(band_u, np.where(band_u, il, bone).astype(np.int8))
        if band_l.any():
            emit(band_l, np.where(band_l, iu, bone).astype(np.int8))
    with open(OUT / f"{item_id}.bin", "wb") as f:
        f.write(b"WMG1")
        f.write(struct.pack("<II", len(verts), len(idxs)))
        for p, n, t, b in zip(verts, norms, uvs, bns):
            f.write(struct.pack("<8fB3x", *p, *n, *t, int(b)))
        f.write(struct.pack(f"<{len(idxs)}I", *idxs))
    # Main colour (for the colour picker): saturation-weighted hue of the cloth.
    px = np.asarray(Image.fromarray(rgba[:, :, :3]))[alpha]
    hs = np.array([colorsys.rgb_to_hsv(*(c / 255.0)) for c in px[:: max(1, len(px) // 4000)]])
    sat = hs[:, 1]
    if sat.mean() > 0.18:
        ang = hs[:, 0] * 2 * np.pi
        hue = (np.arctan2((np.sin(ang) * sat).sum(), (np.cos(ang) * sat).sum()) / (2 * np.pi)) % 1.0
    else:
        hue = -1.0
    # What the body under it should look like: closed tops / long trousers get a
    # matching under-colour so a gap while moving shows cloth, not skin; anything
    # with open parts (backs, necklines, crop) keeps skin under it.
    fp = m[:, VIEW_X["front"] - 250:VIEW_X["front"] + 250]
    bp = m[:, VIEW_X["back"] - 250:VIEW_X["back"] + 250]
    def cov(panel, x0, x1, y0, y1, flip):
        c0 = 250 + (x0 * PPM if flip else -x1 * PPM)
        c1 = 250 + (x1 * PPM if flip else -x0 * PPM)
        r0, r1 = int(GY - y1 * PPM), int(GY - y0 * PPM)
        return panel[r0:r1, int(c0):int(c1)].mean()
    base = {}
    sl = it["slot"]
    if sl in ("top", "outfit", "dress"):
        closed = min(cov(fp, -0.17, 0.17, 1.02, 1.5, False), cov(bp, -0.17, 0.17, 1.02, 1.5, True)) > 0.93
        long_ = cov(fp, 0.26, 0.34, 1.0, 1.1, False) > 0.6
        short_ = cov(fp, 0.26, 0.34, 1.32, 1.42, False) > 0.6
        if closed:
            pix = img[70:1270][:, 60:1560][alpha]
            base["top"] = 2 if long_ else (0 if short_ else 6)
            base["top_col"] = "%02x%02x%02x" % tuple(int(v) for v in np.median(pix, 0))
    if sl in ("bottom", "outfit"):
        long_legs = cov(fp, 0.06, 0.18, 0.25, 0.4, False) > 0.6
        if long_legs:
            pix = img[70:1270][:, 60:1560][alpha & (np.arange(1200)[:, None] > int(GY - 0.6 * PPM) - 70)]
            if len(pix):
                base["bottom"] = 0
                base["bottom_col"] = "%02x%02x%02x" % tuple(int(v) for v in np.median(pix, 0))
    if sl in ("shoes", "outfit"):
        # Main colour of the shoes: the plain shoe under the piece takes it, so
        # a gap never shows a bare foot.
        pix = img[70:1270][:, 60:1560][alpha]
        if sl == "shoes" and len(pix):
            q = (pix // 32) * 32
            vals, cnt = np.unique(q.reshape(-1, q.shape[-1])[:, :3], axis=0, return_counts=True)
            m = vals[cnt.argmax()] + 16
            base["shoes_col"] = "%02x%02x%02x" % tuple(int(min(255, v)) for v in m)
        elif sl == "outfit":
            base["shoes_col"] = "1c1c1c"
    # Lowest edge of the body part of a top (sleeves don't count): bottoms worn with
    # it are cut a little above this, so a long kurti never shows jeans through it.
    torso = occ & np.isin(bone, [BONES.index(b) for b in ("hips", "spine", "chest")])
    hem = float(Y[torso].min() - VOX / 2) if torso.any() else -1.0
    logo = None
    if "logo" in it:
        lx, ly, face = it["logo"]
        i = int(np.clip(round((lx - xs[0]) / VOX), 0, len(xs) - 1))
        j = int(np.clip(round((ly - ys[0]) / VOX), 0, len(ys) - 1))
        if face in ("-z", "+z"):
            col = np.where(occ[i, j, :])[0]
            if len(col):
                k = col.min() if face == "-z" else col.max()
                z = zs[k] + (-VOX / 2 - 0.003 if face == "-z" else VOX / 2 + 0.003)
                logo = [lx, ly, float(z), face, BONES[int(bone[i, j, k])]]
        else:
            # Side faces: lz given as the third value's partner -> use the outer x.
            k = int(np.clip(round((it["logo_z"] - zs[0]) / VOX), 0, len(zs) - 1))
            row = np.where(occ[:, j, k])[0]
            if len(row):
                ii = row.min() if face == "-x" else row.max()
                x = xs[ii] + (-VOX / 2 - 0.003 if face == "-x" else VOX / 2 + 0.003)
                logo = [float(x), ly, it["logo_z"], face, BONES[int(bone[ii, j, k])]]
    return {"verts": len(verts), "tris": len(idxs) // 3, "hue": round(float(hue), 3), "sat": round(float(sat.mean()), 3), "logo": logo, "hem": round(hem, 3), "base": base}


def main():
    only = sys.argv[1:]
    bare = bare_bodies()
    meta = {}
    mp = OUT / "meta.json"
    if mp.exists():
        meta = json.load(open(mp))
    for item_id, it in ITEMS.items():
        if only and item_id not in only:
            continue
        r = build(item_id, it, bare)
        if r is None:
            continue
        meta[item_id] = {"hue": r["hue"], "sat": r["sat"], "logo": r["logo"], "slot": it["slot"], "body": it["body"], "hem": r["hem"], "base": r["base"]}
        print(f"{item_id:20s} {r['verts']:6d} verts {r['tris']:6d} tris  hue {r['hue']}")
    json.dump(meta, open(mp, "w"), indent=1)


if __name__ == "__main__":
    main()
