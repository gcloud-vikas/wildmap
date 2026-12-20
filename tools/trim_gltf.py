# Keeps only some animations of a .gltf (embedded buffers), halves the key frames and writes a compact .glb.
# Usage: python3 tools/trim_gltf.py in.gltf out.glb Idle,Walk,Gallop,Eating
# Keep only some animations of a .gltf (embedded buffers) and write a compact .glb.
import json, sys, base64, struct
src, dst, keep = sys.argv[1], sys.argv[2], sys.argv[3].split(',')
j = json.load(open(src))
bufs = []
for b in j['buffers']:
    u = b['uri']; bufs.append(base64.b64decode(u.split(',', 1)[1]))
j['animations'] = [a for a in j.get('animations', []) if a['name'] in keep]
# drop tracks for scale (rarely used) to save space; keep rotation/translation
for a in j['animations']:
    used = []
    for ch in a['channels']:
        if ch['target']['path'] == 'scale':
            continue
        used.append(ch)
    smap = {}; ns = []
    for ch in used:
        s = ch['sampler']
        if s not in smap:
            smap[s] = len(ns); ns.append(a['samplers'][s])
        ch['sampler'] = smap[s]
    a['channels'] = used; a['samplers'] = ns
    for sm in ns:
        sm['_dec'] = True
# collect referenced accessors
refs = set()
def walk(o):
    if isinstance(o, dict):
        for k, v in o.items():
            if k in ('indices', 'input', 'output', 'inverseBindMatrices') and isinstance(v, int): refs.add(v)
            elif k == 'attributes': refs.update(v.values())
            else: walk(v)
    elif isinstance(o, list):
        for x in o: walk(x)
walk(j['meshes']); walk(j.get('skins', [])); walk(j['animations'])
dec = set()
for a in j['animations']:
    for sm in a['samplers']:
        sm.pop('_dec', None)
        if sm.get('interpolation', 'LINEAR') == 'LINEAR' and j['accessors'][sm['input']]['count'] > 6:
            dec.add(sm['input']); dec.add(sm['output'])
amap = {}; nacc = []; out = bytearray(); nviews = []
for i, acc in enumerate(j['accessors']):
    if i not in refs: continue
    bv = j['bufferViews'][acc['bufferView']]
    data = bufs[bv.get('buffer', 0)][bv.get('byteOffset', 0): bv.get('byteOffset', 0) + bv['byteLength']]
    # slice just this accessor (views may be shared)
    comp = {5126: 4, 5123: 2, 5125: 4, 5121: 1, 5122: 2, 5120: 1}[acc['componentType']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[acc['type']]
    stride = bv.get('byteStride', comp * n)
    off = acc.get('byteOffset', 0)
    chunk = bytearray()
    ks = list(range(acc['count']))
    if i in dec:
        ks = ks[::2] + ([ks[-1]] if (len(ks) - 1) % 2 else [])
    for k in ks:
        chunk += data[off + k * stride: off + k * stride + comp * n]
    while len(out) % 4: out.append(0)
    nv = {'buffer': 0, 'byteOffset': len(out), 'byteLength': len(chunk)}
    if 'target' in bv: nv['target'] = bv['target']
    out += chunk
    a2 = dict(acc); a2['bufferView'] = len(nviews); a2.pop('byteOffset', None)
    a2['count'] = len(ks)
    if i in dec and 'min' in a2 and acc['type'] == 'SCALAR':
        a2['max'] = [struct.unpack('<f', chunk[-4:])[0]]
    nviews.append(nv); amap[i] = len(nacc); nacc.append(a2)
def remap(o):
    if isinstance(o, dict):
        for k, v in list(o.items()):
            if k in ('indices', 'input', 'output', 'inverseBindMatrices') and isinstance(v, int): o[k] = amap[v]
            elif k == 'attributes': o[k] = {a: amap[b] for a, b in v.items()}
            else: remap(v)
    elif isinstance(o, list):
        for x in o: remap(x)
remap(j['meshes']); remap(j.get('skins', [])); remap(j['animations'])
j['accessors'] = nacc; j['bufferViews'] = nviews
j.pop('images', None); j.pop('textures', None); j.pop('samplers', None)
while len(out) % 4: out.append(0)
j['buffers'] = [{'byteLength': len(out)}]
js = json.dumps(j, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
glb = b'glTF' + struct.pack('<II', 2, 12 + 8 + len(js) + 8 + len(out))
glb += struct.pack('<I', len(js)) + b'JSON' + js + struct.pack('<I', len(out)) + b'BIN\x00' + bytes(out)
open(dst, 'wb').write(glb)
print(dst, len(glb))
