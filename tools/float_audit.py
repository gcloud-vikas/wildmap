#!/usr/bin/env python3
"""Finds parts of people that float away from the rest of them.

Reads the meshes written by tests/float_dump.gd (/tmp/float/*.json), splits each
person into connected pieces, and reports every piece whose nearest point is
more than GAP away from everything else (the body, hair, clothes, other parts).

    python3 tools/float_audit.py [GAP_m] [only_substring]
"""
import glob
import json
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

GAP = float(sys.argv[1]) if len(sys.argv) > 1 else 0.01
ONLY = sys.argv[2] if len(sys.argv) > 2 else ""
STEP = 0.004  # sampling spacing on surfaces (m)


def components(v, tris):
    """Connected pieces of one mesh (vertices welded at 0.5 mm)."""
    key = np.round(v / 0.0005).astype(np.int64)
    _, weld = np.unique(key, axis=0, return_inverse=True)
    weld = weld.ravel()
    parent = np.arange(weld.max() + 1)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    t = weld[tris]
    for a, b, c in t:
        ra, rb, rc = find(a), find(b), find(c)
        if ra != rb:
            parent[rb] = ra
        rc = find(rc)
        ra = find(ra)
        if ra != rc:
            parent[rc] = ra
    roots = np.array([find(x) for x in t[:, 0]])
    out = {}
    for ti, r in enumerate(roots):
        out.setdefault(r, []).append(ti)
    return [np.array(x) for x in out.values()]


def sample(v, tris):
    """Points spread over the triangles (every STEP or so), plus the corners."""
    a, b, c = v[tris[:, 0]], v[tris[:, 1]], v[tris[:, 2]]
    pts = [a, b, c, (a + b + c) / 3]
    area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
    n = np.clip(np.ceil(area / (STEP * STEP)), 0, 400).astype(int)
    big = np.nonzero(n > 1)[0]
    if big.size:
        reps = n[big]
        idx = np.repeat(big, reps)
        r1 = np.random.default_rng(1).random(idx.size)
        r2 = np.random.default_rng(2).random(idx.size)
        flip = r1 + r2 > 1
        r1[flip], r2[flip] = 1 - r1[flip], 1 - r2[flip]
        pts.append(a[idx] + (b[idx] - a[idx]) * r1[:, None] + (c[idx] - a[idx]) * r2[:, None])
    return np.concatenate(pts)


def audit(path):
    d = json.load(open(path))
    pieces = []  # (mesh name, vertices, triangles)
    for m in d["meshes"]:
        v = np.array(m["v"], dtype=np.float64).reshape(-1, 3)
        i = np.array(m["i"], dtype=np.int64)
        if i.size < 3:
            continue
        tris = i[: i.size // 3 * 3].reshape(-1, 3)
        for comp in components(v, tris):
            t = tris[comp]
            a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
            if 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1).sum() < 4e-6:
                continue  # under 2 mm x 2 mm in all: a sliver nobody can see
            pieces.append((m["name"], v, t))
    if len(pieces) < 2:
        return []
    samples = [sample(v, t) for _, v, t in pieces]
    owner = np.concatenate([np.full(len(s), k) for k, s in enumerate(samples)])
    allp = np.concatenate(samples)
    tree = cKDTree(allp)
    bad = []
    sizes = [len(s) for s in samples]
    for k, (name, v, t) in enumerate(pieces):
        s = samples[k]
        # nearest point that belongs to another piece
        # enough neighbours to get past the piece's own points (else a small,
        # densely sampled piece would look cut off when it is not)
        kk = min(len(s) + 16, 3000, len(allp))
        if len(s) > 2000:
            s = s[:: max(1, len(s) // 2000)]
        dist, idx = tree.query(s, k=kk)
        other = owner[idx] != k
        dd = np.where(other, dist, np.inf).min(axis=1)
        gap = float(dd.min())
        if gap > GAP:
            lo = s.min(axis=0)
            hi = s.max(axis=0)
            bad.append((gap, name, lo, hi, sizes[k]))
    return bad


def _one(f):
    return f, audit(f)


def main():
    from multiprocessing import Pool
    files = sorted(glob.glob("/tmp/float/*.json"))
    files = [f for f in files if not ONLY or ONLY in os.path.basename(f)]
    n_bad = 0
    with Pool(os.cpu_count() or 2) as pool:
        results = pool.map(_one, files, chunksize=4)
    for f, res in results:
        name = os.path.basename(f)[:-5]
        for gap, mesh, lo, hi, sz in res:
            n_bad += 1
            c = (lo + hi) / 2
            print(f"FLOAT {name}: {mesh} gap {gap*100:.1f} cm at ({c[0]:.2f}, {c[1]:.2f}, {c[2]:.2f}) size ({(hi-lo)[0]:.2f}, {(hi-lo)[1]:.2f}, {(hi-lo)[2]:.2f})")
    print(f"FLOAT_AUDIT {len(files)} people, {n_bad} floating pieces")


if __name__ == "__main__":
    main()
