import json, struct, numpy as np
def load(f):
    b = open(f, 'rb').read()
    l = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + l])
    bin_ = b[20 + l + 8:]
    def acc(i):
        a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
        ct = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a['componentType']]
        n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
        off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        isz = np.dtype(ct).itemsize
        stride = bv.get('byteStride', isz * n)
        raw = np.frombuffer(bin_, dtype=np.uint8, count=stride * (a['count'] - 1) + isz * n, offset=off)
        out = np.lib.stride_tricks.as_strided(raw, shape=(a['count'], isz * n), strides=(stride, 1)).copy().view(ct)
        return out.reshape(a['count'], n) if n > 1 else out.reshape(-1)
    return j, acc
def world_mats(j):
    import numpy as np
    def local(n):
        if 'matrix' in n: return np.array(n['matrix']).reshape(4, 4).T
        t = np.array(n.get('translation', [0, 0, 0])); r = n.get('rotation', [0, 0, 0, 1]); s = np.array(n.get('scale', [1, 1, 1]))
        x, y, z, w = r
        R = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
        M = np.eye(4); M[:3, :3] = R * s; M[:3, 3] = t; return M
    parent = {}
    for i, n in enumerate(j['nodes']):
        for c in n.get('children', []): parent[c] = i
    W = {}
    def w(i):
        if i in W: return W[i]
        M = local(j['nodes'][i])
        if i in parent: M = w(parent[i]) @ M
        W[i] = M; return M
    for i in range(len(j['nodes'])): w(i)
    return W
