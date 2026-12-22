#!/usr/bin/env python3
"""Vikas's v2 Needleworks sheets (docs/fashion/designs_v2/<id>.jpg, drawn on the v2
body templates but redrawn at their own scale) -> the template frame used by the
importers (docs/fashion/designs/<id>.jpg, 1580 x 1310, same place as
docs/fashion/v2/<sex>_template.png).

Each of the three views is matched on the figure itself: soles on the soles, head
top on the head top (caps: by shoulder width instead), centred on the hips and legs.
The old v1 sheet of the same id, if any, is kept in docs/fashion/designs_v1/.
  python3 tools/fashion/v2_normalize.py [ids...]
"""
import sys, pathlib, shutil, json
import numpy as np
from PIL import Image
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from v2_sheet_measure import measure, masks, refine, head_fit, PAN

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC, DST, OLD = ROOT / "docs/fashion/designs_v2", ROOT / "docs/fashion/designs", ROOT / "docs/fashion/designs_v1"
W, H = 1580, 1310
# head and neck close-ups: fitted on the head (top and width), not the whole figure
CLOSEUPS = {"f_earrings", "f_glasses", "f_pendant", "m_chunky_chain", "m_earrings", "m_glasses"}
# drawn on a re-rendered body at its own place and scale: searched more widely
WIDE = {"f_wrap_top"}
TEMPLATE = {}
tsil = {}


def tmpl(sex):
    if sex not in TEMPLATE:
        a = np.asarray(Image.open(ROOT / f"docs/fashion/v2/{sex}_template.png").convert("RGB")).astype(int)
        TEMPLATE[sex] = measure(a)
        tsil[sex] = masks(a)[0]
    return TEMPLATE[sex]


def normalize_closeup(item, sex, im, a):
    ta = np.asarray(Image.open(ROOT / f"docs/fashion/v2/{sex}_template.png").convert("RGB")).astype(int)
    out = Image.new("RGB", (W, H), (255, 255, 255))
    for x0, x1 in PAN:
        t_ = head_fit(ta, x0, x1, max_rows=150)
        s_ = head_fit(a, x0, x1, max_rows=420)
        s = t_["w"] / s_["w"]
        inv = (1 / s, 0, s_["cx"] - t_["cx"] / s, 0, 1 / s, s_["top"] - t_["top"] / s)
        only = Image.new("RGB", im.size, (255, 255, 255))     # this panel alone
        only.paste(im.crop((x0, 0, x1, im.size[1])), (x0, 0))
        part = only.transform((W, H), Image.AFFINE, inv, resample=Image.BICUBIC, fillcolor=(255, 255, 255))
        tw = x1 - x0
        tx0 = int(t_["cx"] - tw / 2)
        out.paste(part.crop((tx0, 0, tx0 + tw, H)), (tx0, 0))
    return out


def normalize(item):
    sex = "female" if item.startswith("f_") else "male"
    im = Image.open(SRC / f"{item}.jpg").convert("RGB")
    a = np.asarray(im).astype(int)
    if item in CLOSEUPS:
        normalize_closeup(item, sex, im, a).save(DST / f"{item}.jpg", quality=95)
        return
    m = measure(a)
    t = tmpl(sex)
    ssil, sgrey = masks(a)
    hat = item.endswith("_cap")
    out = Image.new("RGB", (W, H), (255, 255, 255))
    for k, (x0, x1) in enumerate(PAN):
        s_, t_ = m[k], t[k]
        if hat or k == 2:
            # caps cover the head top; the side view's shoulders are no measure:
            # scale from the front view's shoulders (or its height for the side)
            f = m[0]
            s = (t[0]["sw"] / f["sw"]) if hat else (t_["bot"] - t_["top"]) / (s_["bot"] - s_["top"])
        else:
            s = (t_["bot"] - t_["top"]) / (s_["bot"] - s_["top"])
        _, s, dx, dy = refine(ssil, sgrey, tsil[sex], x0, x1, s, s_["cx"], s_["bot"], t_["cx"], t_["bot"], 3 if item in WIDE else 1)
        s_ = dict(s_, cx=s_["cx"] - dx / s, bot=s_["bot"] - dy / s)
        if item in WIDE:
            _, s, dx, dy = refine(ssil, sgrey, tsil[sex], x0, x1, s, s_["cx"], s_["bot"], t_["cx"], t_["bot"])
            s_ = dict(s_, cx=s_["cx"] - dx / s, bot=s_["bot"] - dy / s)
        # sheet -> template: x_t = t.cx + (x - s.cx) * s, y_t = t.bot + (y - s.bot) * s
        # PIL affine takes the inverse map (template -> sheet)
        inv = (1 / s, 0, s_["cx"] - t_["cx"] / s, 0, 1 / s, s_["bot"] - t_["bot"] / s)
        tw = int((x1 - x0) * 1.0)
        tx0 = int(t_["cx"] - tw / 2)
        part = im.transform((W, H), Image.AFFINE, inv, resample=Image.BICUBIC, fillcolor=(255, 255, 255))
        out.paste(part.crop((tx0, 0, tx0 + tw, H)), (tx0, 0))
    if (DST / f"{item}.jpg").exists() and not (OLD / f"{item}.jpg").exists():
        OLD.mkdir(exist_ok=True)
        shutil.copy(DST / f"{item}.jpg", OLD / f"{item}.jpg")
    out.save(DST / f"{item}.jpg", quality=95)


if __name__ == "__main__":
    ids = sys.argv[1:] or sorted(p.stem for p in SRC.glob("*.jpg"))
    for i in ids:
        normalize(i)
        print("normalized", i)
