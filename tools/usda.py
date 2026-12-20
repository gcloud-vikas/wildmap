# Minimal USDA reader for Quaternius exports: meshes, subsets, materials, skeleton.
import re, numpy as np
def _arr(txt, name):
    m = re.search(r'\b' + re.escape(name) + r'\s*=\s*\[', txt)
    if not m: return None
    i = m.end(); depth = 1; j = i
    while depth:
        c = txt[j]
        if c == '[': depth += 1
        elif c == ']': depth -= 1
        j += 1
    return txt[i:j - 1]
def nums(s):
    return np.array([float(x) for x in re.findall(r'-?\d+\.?\d*(?:e-?\d+)?', s)])
def block(txt, start):
    i = txt.index('{', start); depth = 1; j = i + 1
    while depth:
        if txt[j] == '{': depth += 1
        elif txt[j] == '}': depth -= 1
        j += 1
    return txt[i:j]
def read(path):
    t = open(path).read()
    mats = {}
    for m in re.finditer(r'def Material "(\w+)"', t):
        b = block(t, m.end())
        c = re.search(r'diffuseColor = \(([^)]*)\)', b)
        mats[m.group(1)] = [float(x) for x in c.group(1).split(',')] if c else [0.7, 0.7, 0.7]
    meshes = []
    for m in re.finditer(r'def Mesh "([\w.]+)"', t):
        b = block(t, m.end())
        pts = nums(_arr(b, 'point3f[] points')).reshape(-1, 3)
        cnt = nums(_arr(b, 'int[] faceVertexCounts')).astype(int)
        idx = nums(_arr(b, 'int[] faceVertexIndices')).astype(int)
        mat = re.search(r'rel material:binding = </root/_materials/(\w+)>', b)
        face_mat = [mat.group(1) if mat else 'Skin'] * len(cnt)
        for s in re.finditer(r'def GeomSubset "(\w+)"', b):
            sb = block(b, s.end())
            fi = nums(_arr(sb, 'int[] indices')).astype(int)
            mm = re.search(r'material:binding = </root/_materials/(\w+)>', sb)
            for f in fi: face_mat[f] = mm.group(1) if mm else s.group(1)
        ji = _arr(b, 'int[] primvars:skel:jointIndices'); jw = _arr(b, 'float[] primvars:skel:jointWeights')
        es = re.search(r'jointIndices = \[.*?\]\s*\(\s*elementSize = (\d+)', b, re.S)
        es = int(es.group(1)) if es else 1
        J = nums(ji).astype(int).reshape(-1, es) if ji else None
        W = nums(jw).reshape(-1, es) if jw else None
        tris, tmat = [], []
        k = 0
        for fc, n in enumerate(cnt):
            poly = idx[k:k + n]; k += n
            for q in range(1, n - 1):
                tris.append([poly[0], poly[q], poly[q + 1]]); tmat.append(face_mat[fc])
        meshes.append({'name': m.group(1), 'p': pts, 't': np.array(tris), 'm': tmat, 'J': J, 'W': W})
    joints = None
    jm = _arr(t, 'uniform token[] joints')
    if jm: joints = re.findall(r'"([^"]+)"', jm)
    bind = _arr(t, 'uniform matrix4d[] bindTransforms')
    B = nums(bind).reshape(-1, 4, 4) if bind else None
    return {'mats': mats, 'meshes': meshes, 'joints': joints, 'bind': B}
