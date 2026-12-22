#!/usr/bin/env python3
"""Turns downloaded motorbike models into what the game needs: body, steering, front wheel, rear wheel,
upright and straight, in metres, front along +z, brand logos left out, paint marked so the game can recolour it.

  python3 -I tools/cut_bikes.py [bike ...]      reads assets/models/bikes/<bike>.glb, writes <bike>-0..3.geo and <bike>.txt

How the parts are found: every model is broken into connected pieces. The two big round ones on the ground are the tyres.
Pieces centred on an axle turn with that wheel, and so do rings of equal pieces around it (spokes, bolts, tyre knobs).
What sits in front of the steering line turns with the bars. The rest is body."""
import io, json, os, struct, sys
import numpy as np
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
Image.MAX_IMAGE_PIXELS = None
DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'models', 'bikes')
VTX = np.dtype([('p', '<f4', 3), ('n', '<f4', 3), ('uv', '<f4', 2), ('col', 'u1', 4), ('mr', 'u1', 4), ('jn', 'u1', 4), ('wt', 'u1', 4)])
PAINT, LAMP = 200, 255                                   # kinds of surface the shaders know (Vtx.mr.w); PAINT + 1 = keeps its own colour even on a bike with a picture

# ---------------------------------------------------------------- reading .glb
TYPE = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def glb(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; o = 20 + n
    return json.loads(b[20:20 + n]), b[o + 8:o + 8 + struct.unpack('<I', b[o:o + 4])[0]]
def accessor(j, bn, i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); t = np.dtype(TYPE[a['componentType']]); k = WIDE[a['type']]; st = v.get('byteStride', 0)
    if st and st != t.itemsize * k:
        raw = np.frombuffer(bn, 'u1', st * (a['count'] - 1) + t.itemsize * k, o); idx = np.arange(a['count'])[:, None] * st + np.arange(t.itemsize * k); return raw[idx].copy().view(t).reshape(-1, k)
    return np.frombuffer(bn, t, a['count'] * k, o).reshape(-1, k)
def local(n):
    if 'matrix' in n: return np.array(n['matrix'], float).reshape(4, 4).T
    x, y, z, w = n.get('rotation', [0, 0, 0, 1]); M = np.eye(4)
    M[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(n.get('scale', [1, 1, 1]))
    M[:3, 3] = n.get('translation', [0, 0, 0]); return M
# file axes -> ours. Files are right-handed, our world is left-handed, so one axis is mirrored and writing stays readable
AXES = {'x': [[0, 0, 1], [0, 1, 0], [1, 0, 0]], '-x': [[0, 0, -1], [0, 1, 0], [-1, 0, 0]], 'z': [[-1, 0, 0], [0, 1, 0], [0, 0, 1]], '-z': [[1, 0, 0], [0, 1, 0], [0, 0, -1]]}

class Bit:                                                # one connected piece: v = triangle corners (n,3,3), nr = normals, uv
    def __init__(s, mat, v, nr, uv, spec): s.mat, s.v, s.nr, s.uv, s.spec = mat, v, nr, uv, spec; s.part = 0; s.box()
    def box(s): q = s.v.reshape(-1, 3); s.lo, s.hi = q.min(0), q.max(0); s.c = (s.lo + s.hi) / 2; s.d = s.hi - s.lo; s.n = len(s.v)
    def turn(s, R, at): s.v = (s.v - at) @ R.T + at; s.nr = s.nr @ R.T; s.box()

def pieces(path, axis, skip):
    j, bn = glb(path); A = np.array(AXES[axis], float); out = []
    def go(i, M):
        nd = j['nodes'][i]; W = M @ local(nd)
        for pr in j['meshes'][nd['mesh']]['primitives'] if 'mesh' in nd else []:
            m = j['materials'][pr['material']] if 'material' in pr else {}; name = m.get('name', '-')
            if any(s in name for s in skip): continue
            at = pr['attributes']; L = A @ W[:3, :3]; p = accessor(j, bn, at['POSITION']).astype(float) @ L.T + A @ W[:3, 3]; f = accessor(j, bn, pr['indices']).ravel().astype(int).reshape(-1, 3); nr = accessor(j, bn, at['NORMAL']).astype(float) @ np.linalg.inv(L)
            nr /= np.maximum(np.linalg.norm(nr, axis=1), 1e-12)[:, None]; uv = accessor(j, bn, at['TEXCOORD_0']).astype(float) if 'TEXCOORD_0' in at else np.zeros((len(p), 2)); size = np.ptp(p, 0).max()
            k = np.unique(np.round(p / size, 6), axis=0, return_inverse=True)[1].ravel(); g = k[f]; e = np.r_[g[:, [0, 1]], g[:, [1, 2]]]; c = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (k.max() + 1,) * 2), directed=False)[1][g[:, 0]]
            pb = m.get('pbrMetallicRoughness', {}); spec = (pb.get('baseColorFactor', [1, 1, 1, 1])[:3], pb.get('metallicFactor', 1), pb.get('roughnessFactor', 1)); order = np.argsort(c, kind='stable')
            for t in np.split(f[order], np.flatnonzero(np.diff(c[order])) + 1): out.append(Bit(name, p[t], nr[t], uv[t], spec))
        for c in nd.get('children', []): go(c, W)
    for r in j['scenes'][j.get('scene', 0)]['nodes']: go(r, np.eye(4))
    return j, bn, out

# ---------------------------------------------------------------- finding and straightening the parts
def tyres(bits):
    lo = np.min([b.lo for b in bits], 0); S = np.max([b.hi for b in bits], 0)[2] - lo[2]
    r = [b for b in bits if b.d[1] > .2 * S and abs(b.d[1] - b.d[2]) < .02 * S and b.lo[1] < lo[1] + .02 * S]; mid = np.mean([b.c[2] for b in r])
    return max((b for b in r if b.c[2] > mid), key=lambda b: b.d[1]), max((b for b in r if b.c[2] <= mid), key=lambda b: b.d[1])
def axle(b):                                              # the direction a tyre is thinnest in
    q = b.v.reshape(-1, 3); a = np.linalg.eigh(np.cov((q - q.mean(0)).T))[1][:, 0]; return a if a[0] > 0 else -a
def about(ax, a):
    ax = ax / np.linalg.norm(ax); K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K
def onto(a, b): x = np.cross(a, b); s = np.linalg.norm(x); return np.eye(3) if s < 1e-9 else about(x, np.arctan2(s, a @ b))
def fit(bits, base):                                      # wheels `base` metres apart, tyres on the ground, the middle between them at the origin
    f, r = tyres(bits); s = base / (f.c[2] - r.c[2]); at = np.array([r.c[0], min(f.lo[1], r.lo[1]), (f.c[2] + r.c[2]) / 2])
    for b in bits: b.v = (b.v - at) * s; b.box()
    return f, r
def spin(bits, wheel, part):
    R = wheel.d[1] / 2; hw = wheel.d[0] / 2; ring = {}
    for b in bits:
        if b.part: continue
        q = b.v.reshape(-1, 3)
        if np.hypot(q[:, 1] - wheel.c[1], q[:, 2] - wheel.c[2]).max() > R * 1.09 or abs(b.c[0] - wheel.c[0]) > hw + .09: continue
        rr = np.hypot(q[:, 1] - wheel.c[1], q[:, 2] - wheel.c[2]); e = np.hypot(b.c[1] - wheel.c[1], b.c[2] - wheel.c[2])
        if e < max(.012, .06 * max(b.d[1:])) or (rr.min() > .75 * R and abs(b.c[0] - wheel.c[0]) < hw * .95 and b.d.max() < .2): b.part = part      # centred on the axle, or a lump on the tyre itself
        else: ring.setdefault((b.n, round(e / .012)), []).append(b)
    for (n, e) in sorted(ring):                           # three or more equal pieces spread evenly round the axle
        g = ring[(n, e)] + ring.get((n, e + 1), []); u = np.array([[b.c[1] - wheel.c[1], b.c[2] - wheel.c[2]] for b in g]); u /= np.linalg.norm(u, axis=1)[:, None]
        if len(g) >= 3 and np.linalg.norm(u.mean(0)) < .34:
            for b in g: b.part = part

# ---------------------------------------------------------------- the bikes. look(bit) gives colour (linear), metal, roughness, clear coat, kind; None leaves the piece out
RUBBER = ((.0170, .0165, .0160), 0, .82, 0, 0); SCREEN = ((.050, .050, .053), 0, .07, 1, 0); RED = ((.68, .0015, .001), 0, .24, .12, LAMP); WHITE = ((.86, .80, .66), 0, .24, .18, LAMP); AMBER = ((.70, .16, .008), 0, .12, 1, 0)
def paint(rough=.34, coat=1.0): return ((1, 1, 1), 0, rough, coat, PAINT)
def table(T, rest=None):
    def look(b):
        for k, v in T.items():
            if k in b.mat: return v(b) if callable(v) else v
        if rest: return rest(b)
        c, m, r = b.spec; return (c, m, max(r, .16), 0, 0)
    return look
MIRROR = ((.75, .76, .78), 1, .05, 0, 0)
def sport_glass(b):
    if abs(b.c[0]) > .25: return MIRROR
    if b.c[2] > .7 and b.c[1] < .85: return WHITE if b.d.max() < .05 else None      # no glass in front of the headlamps: it would hide them
    if b.c[2] < -.6: return None if b.n > 5000 else AMBER if abs(b.c[0]) > .1 else RED
    return SCREEN
def sport_chrome(b): return WHITE if b.c[2] > .69 and .69 < b.c[1] < .79 and .05 < abs(b.c[0]) < .16 and b.d[1] < .07 else ((.72, .72, .73), 1, .20, 0, 0)
def blob(c, size, spec, e=.45, nu=20, nv=11):              # a rounded box, for tail lamps the models came without
    u = np.linspace(0, 2 * np.pi, nu + 1); v = np.linspace(-np.pi / 2, np.pi / 2, nv); U, V = np.meshgrid(u, v); pw = lambda x, k: np.sign(x) * np.abs(x) ** k; h = np.array(size) / 2
    shape = lambda k: np.stack([pw(np.cos(V), k) * pw(np.cos(U), k), pw(np.sin(V), k), pw(np.cos(V), k) * pw(np.sin(U), k)], -1); P = shape(e) * h + np.array(c); N = shape(2 - e) / h; N /= np.maximum(np.linalg.norm(N, axis=-1), 1e-9)[..., None]; q = []
    for i in range(nv - 1):
        for j in range(nu): q += [[(i, j), (i, j + 1), (i + 1, j + 1)], [(i, j), (i + 1, j + 1), (i + 1, j)]]
    q = np.array(q); b = Bit('blob', P[q[..., 0], q[..., 1]], N[q[..., 0], q[..., 1]], np.full((len(q), 3, 2), .01), spec); b.spec = spec; return b
def gold(c, r): return lambda b: (c, 1, r, 0, 0)
def scram_rest(b):                                        # the whole model came in one dull roughness: decide what is metal
    c, m, r = b.spec; k = b.mat; bright = max(c)
    if any(s in k for s in ('Protector', 'rezina')): return RUBBER if b.d.max() > .10 or b.part > 1 else ((.03, .03, .032), 0, .75, 0, 0)
    if any(s in k for s in ('Boltu', 'Tormoz', 'Disk', 'Tsep', 'Podnog', 'Seriy', 'Glysh', 'serebro', 'Krepezh', 'Kolod', 'phong', 'lambert', 'obod')): return (tuple(min(1, x * 1.9 + .03) for x in c), 1, .34, 0, 0)
    if 'Dvigatel' in k: return (tuple(x * 1.5 + .02 for x in c), .8, .42, 0, 0)
    if 'Provoda' in k: return (c, 0, .6, 0, 0)
    return (c, 0, .42 if bright < .1 else .5, .25 if bright < .1 else 0, 0)

BIKES = {
    'sport': dict(axis='z', base=1.473, skip=('decals',), rake=.42, head=(.95, .40),
        steer=lambda b, f: f(b.c) > -.02 and b.c[1] < .60 and abs(b.c[0]) < .17 and b.d[2] < .5 or (.85 < b.c[1] < 1.08 and .13 < abs(b.c[0]) < .37 and .27 < b.c[2] < .56 and b.d[2] < .25 and 'carpaint' not in b.mat and not (b.c[1] > 1.0 and abs(b.c[0]) > .22)),
        look=table({'carpaint': paint(.30), 'paintRed': paint(.38, .7), 'chrome': sport_chrome, 'glass_clear': sport_glass, 'glass_red': lambda b: RED if b.c[1] > .85 else ((.30, .008, .006), 0, .2, 1, 0), 'glass_orange': AMBER, 'tire_sw': RUBBER, 'leather': ((.012, .012, .012), 0, .58, 0, 0), 'paintGold': gold((.62, .40, .12), .30), 'metal_black': ((.05, .05, .052), 1, .42, .3, 0), 'plastic_rough_grey': ((.018, .018, .019), 0, .45, .15, 0)})),
    'cruiser': dict(axis='-z', base=1.695, skip=('Floor',), rake=.62, head=(.93, .33), pics=('base', 'arm', 'nor'),
        steer=lambda b, f: f(b.c) > -.05 or (b.c[1] > .885 and abs(b.c[0]) > .15), look=None, add=[((0, .625, -1.052), (.105, .050, .045), RED), ((0, .625, -1.040), (.122, .066, .040), ((.02, .02, .021), 0, .30, 1, PAINT + 1))]),
    'scrambler': dict(axis='x', base=1.433, skip=('Speedometr_Tablo', 'Tahometr_tablo'), rake=.43, head=(.95, .33), crooked='Ryl_Vilka', add=[((0, .842, -.668), (.120, .030, .030), RED)],
        steer=lambda b, f: f(b.c) > -.045 or (b.c[1] > .955 and b.c[2] > .12 and (abs(b.c[0]) > .10 or b.c[2] > .2)), drop=lambda b: b.hi[1] < .30 and b.lo[1] < .16 and abs(b.c[2] + .08) < .13 and b.c[0] < -.05,
        look=table({'Benzobak': paint(.36), 'Ryl_Vilka': gold((.70, .44, .10), .30), 'Vilka_dark': gold((.45, .28, .06), .38), 'Zerkalo': MIRROR, 'BytilsGit': ((.40, .42, .46), 0, .25, .6, 0), 'Prozrach_pov': AMBER, 'Prozrach1': None, 'StopSignal': RED, 'Lampochka': WHITE, 'Fara_lampochki': WHITE, 'Fara_vnytri': ((.7, .7, .7), 1, .2, 0, 0), 'Sidenie_kozha1': ((.150, .070, .034), 0, .50, .1, 0), 'Sidenie_kozha_dark': ((.075, .036, .020), 0, .60, 0, 0), 'Kozha_svetl': ((.20, .10, .05), 0, .5, 0, 0)}, scram_rest)),
    'nineteen': dict(axis='-x', base=1.362, skip=('hild',), rake=.45, head=(.95, .33), pics=('plate',), add=[((0, .665, -.742), (.085, .060, .040), RED), ((0, .665, -.728), (.098, .073, .040), ((.02, .02, .021), 0, .30, 1, 0))],
        steer=lambda b, f: f(b.c) > -.045 or (b.c[1] > .965 and b.c[2] > .12),
        look=table({'Material.001': RUBBER, 'Material.004': RUBBER, 'Material.003': ((1, 1, 1), 0, .42, .5, 0), 'Material.005': ((.72, .70, .66), 0, .34, 1, 0), 'Material.006': ((.030, .016, .010), 0, .8, 0, 0), 'bak': paint(.32), 'red_paint': ((.50, .016, .014), 0, .22, 1, 0), 'yelow': ((.45, .20, .02), 0, .3, .5, 0), 'brown_skin': ((.120, .044, .018), 0, .50, .1, 0), 'fara': WHITE, 'diskl': ((.45, .45, .46), 1, .28, 0, 0), 'chrome': ((.62, .62, .63), 1, .14, 0, 0), 'black_paint': ((.018, .018, .019), 0, .24, 1, 0), 'metall': ((.32, .32, .33), 1, .42, 0, 0), 'Material': ((.02, .02, .02), 0, .7, 0, 0), 'material': paint(.32)})),
}

def cruiser_look(b):                                      # one picture for the whole bike; the painted sheet metal is marked by where it is, which also gets rid of the badge on the tank
    tank = b.lo[1] > .60 and b.hi[1] > .80 and abs(b.c[2]) < .32 and b.d[2] > .30 and b.d[0] > .10; fender = b.part == 0 and b.c[2] < -.60 and b.hi[1] > .62 and b.d[2] > .30 and b.lo[1] > .40; front = b.part == 1 and abs(b.c[0]) < .02 and b.d[2] > .24 and b.d[1] > .20 and b.d[0] < .20 and b.c[1] < .62 and b.c[2] > .45
    if (tank or fender or front) and b.d[0] < .34: return paint(.22)
    if b.part == 1 and .72 < b.c[1] < .95 and b.c[2] > .47 and b.d[2] < .035 and b.d[1] > .09: return WHITE
    return ((1, 1, 1), 0, 0, .10, 0)
BIKES['cruiser']['look'] = cruiser_look

def pack(bits, look):
    V = []
    for b in bits:
        s = b.spec if b.mat == 'blob' else look(b)
        if s is None: continue
        c, m, r, coat, kind = s; v = np.zeros(b.n * 3, VTX); v['p'] = b.v.reshape(-1, 3); v['n'] = b.nr.reshape(-1, 3); v['uv'] = b.uv.reshape(-1, 2); v['col'] = [*(np.sqrt(np.clip(c, 0, 1)) * 255).round().astype(int), 255]; v['mr'] = [round(m * 255), round(r * 255), round(coat * 255), kind]; v['wt'] = [255, 0, 0, 0]; V.append(v)
    return np.concatenate(V) if V else np.zeros(0, VTX)
def write(path, v):                                       # equal corners become one
    raw = v.view('V48').ravel(); u, i = np.unique(raw, return_inverse=True)
    with open(path, 'wb') as f: f.write(struct.pack('<3I', 48, len(u), len(i))); f.write(u.tobytes()); f.write(i.ravel().astype('<u4').tobytes())

def cut(name, save=True):
    S = BIKES[name]; j, bn, bits = pieces(os.path.join(DIR, name + '.glb'), S['axis'], S['skip']); f, r = fit(bits, S['base'])
    if 'crooked' in S:                                    # parked on its side stand with the bars turned: stand it up, then turn the front wheel straight
        R = onto(axle(r), np.array([1., 0, 0])); [b.turn(R, r.c.copy()) for b in bits]; f, r = fit(bits, S['base'])
        leg = max((b for b in bits if S['crooked'] in b.mat), key=lambda b: b.d[1]); q = leg.v.reshape(-1, 3); s = np.linalg.eigh(np.cov((q - q.mean(0)).T))[1][:, 2]; s *= np.sign(s[1]); s[0] = 0; s /= np.linalg.norm(s); S['rake'] = float(np.arctan2(-s[2], s[1]))
        a = axle(f); x = np.array([1., 0, 0]); phi = np.arctan2(np.cross(x, a) @ s, a @ x); fwd = np.cross(x, s); e = f.c[0] / np.sin(phi) if abs(phi) > .02 else 0; p0 = f.c - e * (np.cos(phi) * fwd + np.sin(phi) * x); S['head'] = (.95, float(p0[2] + (.95 - p0[1]) * s[2] / s[1])); print(name, 'was turned by %.1f degrees, rake %.1f, axle ahead of the steering axis by %.3f m' % (np.degrees(phi), np.degrees(S['rake']), e))
    y0, z0 = S['head']; ahead = lambda c: c[2] - (z0 + (y0 - c[1]) * np.tan(S['rake']))
    if 'crooked' in S:
        R = about(s, -phi)
        for b in bits:
            if S['steer'](b, ahead) or np.linalg.norm(b.c - f.c) < f.d[1] * .56: b.turn(R, p0); b.part = 1
        for b in bits: b.part = 0
        f, r = fit(bits, S['base'])
    if 'drop' in S: bits = [b for b in bits if not S['drop'](b)]
    spin(bits, f, 2); spin(bits, r, 3)
    for b in bits:
        if b.part == 0 and (S['steer'](b, ahead) or (np.hypot(*(np.maximum(abs(b.lo - f.c), abs(b.hi - f.c))[1:])) < f.d[1] * .56 and abs(b.c[0]) < .2)): b.part = 1
    bits += [blob(*a) for a in S.get('add', ())]
    ax = np.array([0, np.cos(S['rake']), -np.sin(S['rake'])]); info = 'front %.4f %.4f %.4f %.4f\nrear %.4f %.4f %.4f %.4f\npivot 0 %.4f %.4f\naxis 0 %.4f %.4f\n' % (*f.c, f.d[1] / 2, *r.c, r.d[1] / 2, y0, z0, ax[1], ax[2])
    if save:
        n = []
        for k in range(4):
            v = pack([b for b in bits if b.part == k], S['look']); o = f.c if k == 2 else r.c if k == 3 else np.zeros(3); v['p'] -= o.astype('f4')
            if 'plate' in S.get('pics', ()):              # one small picture: everything without it looks at a white spot of the same picture
                keep = np.concatenate([np.full(b.n * 3, 'Material.003' in b.mat) for b in bits if b.part == k and (b.mat == 'blob' or S['look'](b) is not None)]) if len(v) else np.zeros(0, bool); v['uv'][~keep] = (.01, .01)
            write(os.path.join(DIR, '%s-%d.geo' % (name, k)), v); n.append(len(v) // 3)
        open(os.path.join(DIR, name + '.txt'), 'w').write(info); print('%-10s %s triangles, wheels %.3f m apart' % (name, n, f.c[2] - r.c[2]))
        want = {'base': 0, 'arm': 1, 'nor': 3, 'plate': 1}
        for p in S.get('pics', ()):
            im = j['images'][want[p]]; v = j['bufferViews'][im['bufferView']]; Image.open(io.BytesIO(bn[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])).convert('RGBA').save(os.path.join(DIR, '%s-%s.png' % (name, p)))
    return bits, f, r, info
if __name__ == '__main__':
    with ProcessPoolExecutor(4) as ex: [None for _ in ex.map(cut, sys.argv[1:] or list(BIKES), [True] * 9)]
