# Hairstyles for the real body (Medium+): Quaternius's free CC0 "Background Posed
# Humans" hair meshes (S_MaleHairstyle_1-4, S_FemaleHairstyle_1-4, USDA from the
# chibifire-stages/quaternius-stage mirror), fitted to each body's head and saved in
# our rest pose (head bone) to assets/body/hair.json.
# Usage: python3 tools/hair_mesh.py <folder with the .usda files>
import sys, json, pathlib, numpy as np
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from usda import read

ROOT = pathlib.Path(__file__).resolve().parents[1]
src = pathlib.Path(sys.argv[1])
body = json.load(open(ROOT / "assets/body/body.json"))
out = {}
for sex in [s for s in ("m", "f", "k") if s in body]:
    b = body[sex]
    V = np.array(b["v"]).reshape(-1, 3)
    J = np.array(b["j"]).reshape(-1, 4)
    I = np.array(b["i"]).reshape(-1, 3)
    R = np.array(b["r"])
    hair_v = np.unique(I[R == 2])
    head = (J[:, 0] == body["bones"].index("head"))
    head[hair_v] = False
    H = V[head]
    top = V[J[:, 0] == body["bones"].index("head")][:, 1].max()
    skull = H[H[:, 1] > np.percentile(H[:, 1], 40)]
    hw = np.ptp(skull[:, 0])
    cx = (skull[:, 0].max() + skull[:, 0].min()) / 2
    cz = (skull[:, 2].max() + skull[:, 2].min()) / 2
    front = skull[:, 2].min()
    out[sex] = {}
    for g in ("Male", "Female"):
        for k in range(1, 5):
            d = read(src / f"S_{g}Hairstyle_{k}.usda")
            P, T = [], []
            for me in d["meshes"]:
                p = me["p"]
                p = np.stack([-p[:, 0], p[:, 2], p[:, 1]], 1)       # same turn as the bodies
                T.append(me["t"] + sum(len(x) for x in P))
                P.append(p)
            P = np.concatenate(P); T = np.concatenate(T)
            s = hw * 1.13 / np.ptp(P[:, 0])
            P = P * s
            P[:, 0] += cx - (P[:, 0].max() + P[:, 0].min()) / 2
            P[:, 1] += (top + 0.012) - P[:, 1].max()
            # centred on the skull, a little back (hair is fuller at the back)
            up = P[P[:, 1] > top - 0.12]
            hz = (up[:, 2].max() + up[:, 2].min()) / 2
            P[:, 2] += (cz + 0.01) - hz
            name = f"{g[0]}{k}"
            out[sex][name] = {"v": [round(float(x), 4) for x in P.reshape(-1)], "i": [int(x) for x in T.reshape(-1)]}
            print(sex, name, len(T), "tris")
json.dump(out, open(ROOT / "assets/body/hair.json", "w"), separators=(",", ":"))
