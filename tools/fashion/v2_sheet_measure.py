import numpy as np
from PIL import Image
from scipy import ndimage
PAN=[(60,560),(565,1070),(1075,1580)]
def fg(a):
    mn,mx=a.min(2),a.max(2); r,g,b=a[...,0],a[...,1],a[...,2]
    light=(mn>195)&((mx-mn<30)|((b>=g)&(b-r<70)))
    c=~light
    c=ndimage.binary_opening(c,np.ones((5,5)))
    return c
def panels(a, skip_top=80, skip_bot=50):
    m=fg(a); m[:skip_top]=False; m[a.shape[0]-skip_bot:]=False
    out=[]
    for x0,x1 in PAN:
        sub=m[:,x0:x1]; lab,n=ndimage.label(sub)
        if n==0: out.append(None); continue
        sz=ndimage.sum(sub,lab,range(1,n+1)); k=np.argmax(sz)+1
        ys,xs=np.where(lab==k)
        out.append((ys.min(),ys.max(),(xs.min()+xs.max())/2+x0,xs.max()-xs.min()))
    return out

def measure(a, hat=False):
    m=fg(a); m[:80]=False; m[a.shape[0]-50:]=False
    mn,mx=a.min(2),a.max(2); lum=a.mean(2)
    grey=(mx-mn<28)&(lum>85)&(lum<222)
    res=[]
    for x0,x1 in PAN:
        sub=m[:,x0:x1]; lab,n=ndimage.label(sub)
        sz=ndimage.sum(sub,lab,range(1,n+1)); big=np.where(sz>0.03*sz.max())[0]+1
        comp=np.isin(lab,big)
        ys,xs=np.where(comp)
        bot=ys.max()
        g=comp&grey[:,x0:x1]
        rows=np.where(g.sum(1)>=4)[0]
        top=rows.min()
        h=bot-top
        band=g[int(top+0.55*h):int(top+0.85*h)]
        bys,bxs=np.where(band)
        cx=(np.percentile(bxs,2)+np.percentile(bxs,98))/2+x0
        # shoulder width (front/back): widest grey row in 15%-30% of height
        sw=max(((np.ptp(np.where(r)[0]) if r.any() else 0) for r in g[int(top+0.15*h):int(top+0.3*h)]))
        res.append(dict(top=top,bot=bot,cx=cx,sw=sw))
    return res


def masks(a):
    """(silhouette, bare-skin grey) masks of a sheet or template."""
    m = fg(a); m[:80] = False; m[a.shape[0] - 50:] = False
    mn, mx = a.min(2), a.max(2); lum = a.mean(2)
    grey = (mx - mn < 28) & (lum > 85) & (lum < 222) & m
    return m, grey


def refine(sheet_sil, sheet_grey, t_sil, x0, x1, s, cx_s, bot_s, cx_t, bot_t, wide=1):
    """Fine search of scale and offset: bare skin on the sheet must sit on the template
    body, and the template body must be covered by the sheet figure."""
    ys, xs = np.where(sheet_grey[:, x0:x1]); xs = xs + x0
    fys, fxs = np.where(sheet_sil[:, x0:x1]); fxs = fxs + x0
    ty, tx = np.where(t_sil[:, x0 - 40:x1 + 40]); tx = tx + x0 - 40
    st = slice(None, None, 7)
    ys, xs, ty, tx = ys[st], xs[st], ty[st], tx[st]
    from scipy import ndimage as nd
    H, W = sheet_sil.shape
    best = None
    for ds in np.linspace(1 - 0.06 * wide, 1 + 0.06 * wide, 13):
        ss = s * ds
        for dx in range(-24 * wide, 24 * wide + 1, 3 * wide):
            for dy in range(-24 * wide, 24 * wide + 1, 3 * wide):
                # sheet -> template
                px = (cx_t + (xs - cx_s) * ss + dx).astype(int); py = (bot_t + (ys - bot_s) * ss + dy).astype(int)
                ok = (px >= 0) & (px < t_sil.shape[1]) & (py >= 0) & (py < t_sil.shape[0])
                p1 = t_sil[py[ok], px[ok]].mean()
                # template -> sheet
                qx = (cx_s + (tx - cx_t - dx) / ss).astype(int); qy = (bot_s + (ty - bot_t - dy) / ss).astype(int)
                ok = (qx >= 0) & (qx < W) & (qy >= 0) & (qy < H)
                p2 = sheet_sil[qy[ok], qx[ok]].mean()
                sc = p1 + p2
                if best is None or sc > best[0]:
                    best = (sc, ss, dx, dy)
    return best


def head_fit(a, x0, x1, top_skip=60, max_rows=420):
    """Head of the figure in one panel: (top row, centre x, width at cheek level,
    height to the neck) from the silhouette (thin things like earring hooks and
    glasses temples are opened away first). max_rows: how far down the head can
    reach at this sheet's scale."""
    m = fg(a)
    m[:top_skip] = False
    sub = ndimage.binary_opening(m[:, x0:x1], structure=np.ones((9, 9)))
    lab, n = ndimage.label(sub)
    if n == 0:
        return None
    sz = ndimage.sum(sub, lab, range(1, n + 1))
    sub = np.isin(lab, np.where(sz > 0.05 * sz.max())[0] + 1)
    rows = np.where(sub.any(1))[0]
    top = rows.min()
    w = np.array([np.ptp(np.where(sub[r])[0]) if sub[r].any() else 0 for r in range(top, min(top + max_rows, sub.shape[0]))], float)
    ws = np.convolve(w, np.ones(7) / 7, mode="same")
    q = len(ws)
    k_max = int(np.argmax(ws[:int(q * 0.7)]))
    k_neck = k_max + int(np.argmin(ws[k_max:int(q * 0.95)]))
    head = sub[top:top + k_neck]
    cols = np.where(head.any(0))[0]
    return dict(top=top, cx=(cols.min() + cols.max()) / 2 + x0, w=float(ws[k_max]), h=float(k_neck))
