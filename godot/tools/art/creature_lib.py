# Edin — Canavar heykel kitaplığı: işaretli uzaklık alanı (SDF) ile kaslı organik gövde → yüzey ayrıntısı (kürk, pul, tüy, bukle, çatlak)
# → düşük üçgenli mesh → renk + normal (+ışıma) dokusu pişirme → iskelet → GLB. Kullanım: make_creatures.py.
# Uzay: Z yukarı, yaratık -Y'ye bakar (Godot'da +Z), sol taraf +X. Renkler sRGB yazılır.
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector, bvhtree
from scipy.ndimage import map_coordinates, distance_transform_edt
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
from PIL import Image
V = Vector; MODELS = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'models'))
_R = np.random.default_rng(7); _N = [_R.random((32, 32, 32), dtype=np.float32) for _ in range(3)]
def noise(p, f=1.0, i=0): return map_coordinates(_N[i], (p * f).T, order=1, mode='grid-wrap', prefilter=False) * 2 - 1
def fbm(p, f=1.0, o=3): return sum(noise(p, f * 2 ** k, k % 3) * .5 ** k for k in range(o)) / 1.75
def lin(c): return tuple((x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c)
def nz(v): v = np.asarray(v, float); return v / max(1e-9, np.linalg.norm(v))

class Yaratik:
    def __init__(s, id, bones):
        s.id = id; s.bones = bones; s.names = list(bones); s.pr = []; s.hard = []; s.boya = []; bpy.ops.wm.read_factory_settings(use_empty=True)
    # ------------------------------------------------ organik parçalar
    def _add(s, **k):
        k.setdefault('k', .05); k.setdefault('op', 'add'); k.setdefault('tex', 'deri'); k.setdefault('col', (.6, .45, .35)); k.setdefault('emi', 0); k.setdefault('amp', 1.0); s.pr.append(k); return k
    def cap(s, a, b, ra, rb, bone, flat=None, **k):   # flat: (eksen, oran)
        a = np.array(a, float); b = np.array(b, float); m = max(ra, rb); s._add(t='cap', a=a, b=b, ra=ra, rb=rb, bone=bone, flat=(nz(flat[0]), flat[1]) if flat else None, flow=nz(b - a), lo=np.minimum(a, b) - m * 1.3, hi=np.maximum(a, b) + m * 1.3, **k)
    def yol(s, pts, rs, bone, **k):                   # kapsül zinciri; bone liste olabilir
        for i in range(len(pts) - 1): s.cap(pts[i], pts[i + 1], rs[i], rs[i + 1], bone[i] if isinstance(bone, list) else bone, **k)
    def ell(s, c, r, bone, dir=None, side=None, flow=None, **k):   # dir: r[2] ekseninin yönü, side: r[0] yönü
        c = np.array(c, float); r = np.array(r, float); z = nz(dir) if dir is not None else np.array([0, 0, 1.]); x = np.array(side, float) if side is not None else (np.array([1., 0, 0]) if abs(z[0]) < .9 else np.array([0, 1., 0]))
        x = nz(x - z * x.dot(z)); M = np.stack([x, np.cross(z, x), z]); s._add(t='ell', c=c, r=r, M=M, bone=bone, flow=nz(flow) if flow is not None else z, lo=c - r.max(), hi=c + r.max(), **k)
    def buyut(s, f, c=(0, -.04, 2.06), kemik=('bas', 'cene')):   # verilen kemiklere bağlı parçaları c çevresinde büyüt
        c = np.array(c, float); var = lambda b: (b in kemik) if isinstance(b, str) else (any(x[0] in kemik for x in b) if isinstance(b, list) else False)
        for q in s.pr:
            if not var(q['bone']): continue
            if q['t'] == 'cap': q['a'] = c + (q['a'] - c) * f; q['b'] = c + (q['b'] - c) * f; q['ra'] *= f; q['rb'] *= f
            else: q['c'] = c + (q['c'] - c) * f; q['r'] = q['r'] * f
            q['lo'] = c + (q['lo'] - c) * f; q['hi'] = c + (q['hi'] - c) * f
        s.hard = [(([tuple(c + (np.array(v) - c) * f) for v in h[0]], *h[1:]) if var(h[3]) else h) for h in s.hard]
    def iki(s, f):                                    # f(işaret, 'L'/'R') iki yana
        f(1, 'L'); f(-1, 'R')
    def _d(s, q, P):
        if q['t'] == 'cap':
            ab = q['b'] - q['a']; pa = P - q['a']; h = np.clip(pa @ ab / max(1e-9, ab @ ab), 0, 1); v = pa - h[:, None] * ab; f = 1
            if q['flat']: ax, f = q['flat']; c = v @ ax; v = v + (c * (1 / f - 1))[:, None] * ax
            return (np.sqrt((v * v).sum(1)) - (q['ra'] + (q['rb'] - q['ra']) * h)) * min(1, f)
        l = (P - q['c']) @ q['M'].T; k0 = np.sqrt(((l / q['r']) ** 2).sum(1)); k1 = np.sqrt(((l / q['r'] ** 2) ** 2).sum(1)); return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    # ------------------------------------------------ sert parçalar (paylaşılan malzemeler, köşe rengi)
    def add(s, vs, fs, mat, bone, col, smooth=True, uvk=1.5): s.hard.append((vs, fs, mat, bone, col, smooth, uvk))
    def tube(s, pts, rs, mat, bone, col, n=7, smooth=True, uc=None):   # uc: uç rengi
        pts = [V(p) for p in pts]; vs = []; fs = []; side = None; c = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); side = (d.cross(V((0, 0, 1)) if abs(d.z) < .9 else V((1, 0, 0))) if side is None else side - d * side.dot(d)).normalized(); w = d.cross(side); r = rs[i] if isinstance(rs, (list, tuple)) else rs
            vs += [tuple(p + side * math.cos(a / n * math.tau) * r + w * math.sin(a / n * math.tau) * r) for a in range(n)]; t = i / max(1, len(pts) - 1); c += [tuple(x + (y - x) * t for x, y in zip(col, uc or col))] * n
        for i in range(len(pts) - 1): fs += [(i * n + a, (i + 1) * n + a, (i + 1) * n + (a + 1) % n, i * n + (a + 1) % n) for a in range(n)]
        fs += [tuple(range(n)), tuple(range((len(pts) - 1) * n, len(pts) * n))[::-1]]; s.add(vs, fs, mat, bone, c, smooth)
    def boynuz(s, p, yon, up, L, r, bone, col=(.80, .72, .56), uc=(.22, .16, .12), kiv=1.6, n=9, seg=9, mat='boynuz', halka=.10):  # kıvrılan boynuz
        p = V(p); d = V(yon).normalized(); ax = d.cross(V(up)).normalized(); pts = []; rs = []
        from mathutils import Quaternion
        for i in range(seg + 1): t = i / seg; pts.append(p.copy()); rs.append(max(.003, r * (1 - t) ** .8 * (1 + halka * (i % 2)))); p = p + d * (L / seg); d = Quaternion(ax, kiv / seg) @ d
        s.tube(pts, rs, mat, bone, col, n, True, uc)
    def pence(s, p, yon, L, r, bone, col=(.16, .13, .11), asagi=.9):
        p = V(p); d = V(yon).normalized(); q = p + d * L * .55 + V((0, 0, L * .06)); s.tube([p - d * r, p + d * L * .25, q, p + d * L + V((0, 0, -L * asagi * .5))], [r, r * .95, r * .6, .002], 'boynuz', bone, col, 6)
    def tuy(s, a, b, w, n, bone, c0, c1, bant=None, kalin=.006):   # tek tüy: kök a, uç b, genişlik w, yüzey normali n
        a = V(a); b = V(b); d = b - a; sd = d.cross(V(n)).normalized(); nn = sd.cross(d).normalized(); vs = []; c = []; prof = [(0, .25), (.25, .75), (.6, 1), (.85, .8), (1, .06)]
        for t, k in prof:
            m = a + d * t + nn * (math.sin(t * math.pi) * d.length * .05); vs += [tuple(m - sd * w * k), tuple(m + nn * kalin * 2), tuple(m + sd * w * k)]; q = tuple(x + (y - x) * t for x, y in zip(c0, c1))
            if bant and .5 < t < .9: q = bant
            c += [tuple(x * .78 for x in q), tuple(x * .5 for x in q), q]
        fs = []
        for i in range(len(prof) - 1): o = i * 3; fs += [(o, o + 1, o + 4, o + 3), (o + 1, o + 2, o + 5, o + 4)]
        s.add(vs, fs, 'tuy', bone, c)
    def halka(s, c, eks, r, h, bone, mat='tunc', col=(.85, .75, .6), n=16, et=.012):   # bilezik/kemer; r: (rx, ry)
        c = V(c); z = V(eks).normalized(); x = (V((1, 0, 0)) - z * z.x).normalized() if abs(z.x) < .9 else (V((0, 1, 0)) - z * z.y).normalized(); y = z.cross(x); rx, ry = r if isinstance(r, tuple) else (r, r); pr = [(-.5, 0), (-.5, 1), (-.32, 1.6), (.32, 1.6), (.5, 1), (.5, 0)]; vs = []; fs = []; m = len(pr)
        for i in range(n):
            a = i / n * math.tau
            for hz, e in pr: vs.append(tuple(c + x * math.cos(a) * (rx + e * et) + y * math.sin(a) * (ry + e * et) + z * hz * h))
        for i in range(n):
            for j in range(m - 1): fs.append((i * m + j, ((i + 1) % n) * m + j, ((i + 1) % n) * m + j + 1, i * m + j + 1))
        s.add(vs, fs, mat, bone, col)
    def goz(s, p, yon, r, bone, mat='goz', col=(1, 1, 1)):
        p = V(p); d = V(yon).normalized(); s.tube([p - d * r * .6, p, p + d * r * .55, p + d * r * .8], [r * .8, r, r * .75, r * .2], mat, bone, col, 8)
    # ------------------------------------------------ üretim
    def uret(s, h=.013, tri=5500, doku=1024, emi_col=(1, .45, .1), rough=.75, model=None):
        P = s.pr; lo = np.min([q['lo'] for q in P], 0) - .06; hi = np.max([q['hi'] for q in P], 0) + .06; n = np.ceil((hi - lo) / h).astype(int) + 1; F = np.full(n, .25, np.float32); ax = [lo[i] + np.arange(n[i]) * h for i in range(3)]; M = .16
        for q in P:
            i0 = np.maximum(0, ((q['lo'] - M - lo) / h).astype(int)); i1 = np.minimum(n, ((q['hi'] + M - lo) / h).astype(int) + 2); sl = tuple(slice(a, b) for a, b in zip(i0, i1)); g = np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
            d = s._d(q, g).astype(np.float32).reshape(F[sl].shape); f = F[sl]; k = q['k']
            if q['op'] == 'sub': d = -d; e = np.maximum(k - np.abs(f - d), 0) / k; F[sl] = np.maximum(f, d) + e * e * k * .25
            else: e = np.maximum(k - np.abs(f - d), 0) / k; F[sl] = np.minimum(f, d) - e * e * k * .25
        vt, fc, _, _ = marching_cubes(F, 0, spacing=(h, h, h)); vt = vt + lo; fc = fc[:, ::-1]
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components   # kopuk minik adaları at
        _, lb = connected_components(coo_matrix((np.ones(len(fc) * 2), (np.r_[fc[:, 0], fc[:, 1]], np.r_[fc[:, 1], fc[:, 2]])), shape=(len(vt),) * 2)); big = np.bincount(lb) > 400; kp = big[lb]; ix = np.cumsum(kp) - 1; fc = ix[fc[kp[fc].all(1)]]; vt = vt[kp]
        def normals(v): fn = np.cross(v[fc[:, 1]] - v[fc[:, 0]], v[fc[:, 2]] - v[fc[:, 0]]); o = np.zeros_like(v); [np.add.at(o, fc[:, i], fn) for i in range(3)]; return o / np.maximum(1e-12, np.linalg.norm(o, axis=1))[:, None]
        N0 = normals(vt)
        if (N0 * (vt - vt.mean(0))).sum() < 0: fc = fc[:, ::-1]; N0 = -N0
        # parça ağırlıkları
        A = [q for q in P if q['op'] == 'add']; D = np.stack([np.where(((vt > q['lo'] - .25) & (vt < q['hi'] + .25)).all(1), 0, 9.) for q in A], 1)
        for j, q in enumerate(A): m = D[:, j] == 0; D[m, j] = s._d(q, vt[m])
        dm = D.min(1, keepdims=True); wc = np.exp(-(D - dm) / .012); wc /= wc.sum(1, keepdims=True); wb = np.exp(-(D - dm) / .045); wb /= wb.sum(1, keepdims=True); ids = D.argmin(1)
        col = wc @ np.array([q['col'] for q in A]); emi = wc @ np.array([float(q['emi']) for q in A]); wf = np.exp(-(D - dm) / .06); fl = wf @ np.array([q['flow'] for q in A]); fl -= (fl * N0).sum(1)[:, None] * N0; fl /= np.maximum(1e-6, np.linalg.norm(fl, axis=1))[:, None]; amp = wc @ np.array([q['amp'] for q in A])
        H = np.zeros(len(vt)); shade = np.ones(len(vt)); cen = np.array([(q['a'] + q['b']) / 2 if q['t'] == 'cap' else q['c'] for q in A])
        for tx in sorted({q['tex'] for q in A}):
            w = wc @ np.array([1. if q['tex'] == tx else 0 for q in A]); m = w > .02; p = vt[m]; f = fl[m]; nn = N0[m]
            if tx == 'kurk':
                r = p; al = (r * f).sum(1)[:, None]; q1 = r - f * al * .82; a = noise(q1 + fbm(p, 6)[:, None] * .03, 34) * .6 + noise(q1, 70, 1) * .4; b = noise(p, 9, 2); hh = a * .010 + b * .005; sh = 1 + a * .46 + b * .16
            elif tx in ('pul', 'tuy', 'levha'):
                sz = {'pul': .034, 'tuy': .062, 'levha': .11}[tx]; c = s._cells(p, sz); dd, ii = cKDTree(c).query(p, k=2); r = p - c[ii[:, 0]]; e = np.clip((dd[:, 1] - dd[:, 0]) / sz, 0, 1); al = (r * f).sum(1) / sz; rn = np.random.default_rng(3).random(len(c))[ii[:, 0]]
                dome = 1 - np.exp(-e * 5); hh = (dome * .7 + np.clip(al, -.6, .6) * (.5 if tx != 'levha' else .1)) * sz * .22; sh = .42 + dome * .6 + (rn - .5) * .28 + al * .16
                if tx == 'tuy': sd = np.cross(nn, f); hh += noise(np.stack([(r * sd).sum(1) * 9 + al * .6, rn * 30, al * .4], 1), 9) * .002; sh += np.where(np.abs((r * sd).sum(1)) < .004, -.18, 0)
            elif tx == 'bukle':
                sz = .062; c = s._cells(p, sz); dd, ii = cKDTree(c).query(p, k=2); r = p - c[ii[:, 0]]; sd = np.cross(nn, f); x = (r * f).sum(1); y = (r * sd).sum(1); rr = np.hypot(x, y); e = np.clip((dd[:, 1] - dd[:, 0]) / sz, 0, 1); sp = np.cos(rr / sz * 15 - np.arctan2(y, x)); hh = (1 - np.exp(-e * 6)) * .012 + sp * .004; sh = .5 + (1 - np.exp(-e * 6)) * .45 + sp * .22
            elif tx == 'catlak':
                sz = .13; c = s._cells(p, sz); pj = p + fbm(p, 12)[:, None] * .02; dd, ii = cKDTree(c).query(pj, k=2); e = np.clip((dd[:, 1] - dd[:, 0]) / sz, 0, 1); cr = 1 - np.exp(-e * 9); a = fbm(p, 22); hh = cr * .014 + a * .004; sh = .3 + cr * .7 + a * .2; emi[m] = np.maximum(emi[m], w[m] * np.exp(-e * 26) * (wc[m] @ np.array([float(q.get('cemi', 0)) for q in A])))
            elif tx == 'kabuk': a = fbm(p, 7); b = noise(p, 45, 1); hh = a * .004 + b * .0008; sh = 1 + a * .3 + b * .06
            else: a = fbm(p, 5); b = noise(p, 40, 1); hh = a * .002 + b * .0006; sh = 1 + a * .16 + b * .05
            H[m] += w[m] * hh; shade[m] = shade[m] * (1 - w[m]) + sh * w[m]
        vh = vt + N0 * (H * amp)[:, None]; N1 = normals(vh); shade = 1 + (shade - 1) * np.clip(amp, 0, 1.3)
        # çevresel gölge: alandan örnekle
        ao = np.ones(len(vt))
        for i, st in enumerate((.03, .07, .14, .22)): d = map_coordinates(F, ((vt + N0 * st - lo) / h).T, order=1, mode='nearest'); ao -= np.clip((min(st, .25) - d) / st, 0, 1) * [.22, .2, .16, .12][i]
        col = col * shade[:, None] * np.clip(ao, .28, 1)[:, None] ** .9 * (1 + .10 * np.clip(N0[:, 2:3], -1, 1)) * (1 + .10 * fbm(vt, 2.2)[:, None]); col = np.clip(col, 0, 1)
        for f in s.boya: f(vt, N0, col, emi)
        # düşük üçgenli mesh
        me = bpy.data.meshes.new('hi'); me.from_pydata(vt.tolist(), [], fc.tolist()); ob = bpy.data.objects.new('hi', me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
        m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = tri / len(fc); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d'); me = ob.data
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
        me.calc_tangents(); T = cKDTree(vt); nl = len(me.loops); uv = np.zeros(nl * 2); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); ln = np.zeros(nl * 3); me.loops.foreach_get('normal', ln); ln = ln.reshape(-1, 3); lt = np.zeros(nl * 3); me.loops.foreach_get('tangent', lt); lt = lt.reshape(-1, 3); bs = np.zeros(nl); me.loops.foreach_get('bitangent_sign', bs); lv = np.zeros(nl, int); me.loops.foreach_get('vertex_index', lv); lowv = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get('co', lowv); lowv = lowv.reshape(-1, 3)
        R = doku; tri_l = np.arange(nl).reshape(-1, 3); px = []; bar = []; tid = []
        for t in range(len(tri_l)):
            q = uv[tri_l[t]] * R - .5; a, b, c = q; x0, y0 = np.floor(q.min(0) - 1).astype(int); x1, y1 = np.ceil(q.max(0) + 1).astype(int); den = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(den) < 1e-9: continue
            X, Y = np.meshgrid(np.arange(max(0, x0), min(R, x1 + 1)), np.arange(max(0, y0), min(R, y1 + 1))); X = X.ravel(); Y = Y.ravel(); w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / den; w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / den; w0 = 1 - w1 - w2; m = (w0 > -.02) & (w1 > -.02) & (w2 > -.02); px.append(np.stack([X[m], Y[m]], 1)); bar.append(np.stack([w0[m], w1[m], w2[m]], 1)); tid.append(np.full(m.sum(), t))
        px = np.concatenate(px); bar = np.concatenate(bar); L = tri_l[np.concatenate(tid)]; ip = lambda a: (a[L] * bar[:, :, None]).sum(1); pos = ip(lowv[lv]); nr = ip(ln); nr /= np.linalg.norm(nr, axis=1)[:, None]; tg = ip(lt); tg -= (tg * nr).sum(1)[:, None] * nr; tg /= np.maximum(1e-9, np.linalg.norm(tg, axis=1))[:, None]; bt = np.cross(nr, tg) * bs[L[:, 0]][:, None]
        dd, ii = T.query(pos, k=3); w = 1 / (dd + 1e-4); w /= w.sum(1, keepdims=True); g = lambda a: (a[ii] * w[:, :, None]).sum(1); hn = g(N1); hn /= np.linalg.norm(hn, axis=1)[:, None]; ts = np.stack([(hn * tg).sum(1), (hn * bt).sum(1), np.maximum(.2, (hn * nr).sum(1))], 1); ts /= np.linalg.norm(ts, axis=1)[:, None]
        def img(name, val, bg):
            I = np.zeros((R, R, 3)); I[:] = bg; mk = np.zeros((R, R), bool); I[px[:, 1], px[:, 0]] = val; mk[px[:, 1], px[:, 0]] = True; _, (iy, ix2) = distance_transform_edt(~mk, return_indices=True); I = I[iy, ix2]; p = f'/tmp/edin_{s.id}_{name}.png'; Image.fromarray((np.clip(I, 0, 1) * 255 + .5).astype(np.uint8)[::-1]).save(p); im = bpy.data.images.load(p); im.name = f'{s.id}_{name}'; return im
        ic = img('renk', g(col), .5); inn = img('normal', ts * .5 + .5, (.5, .5, 1)); ie = img('isik', (ip(np.zeros((nl, 1))) + g(emi[:, None])) * np.array(emi_col), 0) if emi.max() > .05 else None
        # tek nesne: gövde + sert parçalar
        bw = np.zeros((len(vt), len(s.names)))
        for j, q in enumerate(A):
            for b, wgt in (q['bone'] if isinstance(q['bone'], list) else [(q['bone'], 1)]): bw[:, s.names.index(b)] += wb[:, j] * wgt
        _, i1 = T.query(lowv); bw = bw[i1]; bm = bmesh.new(); bm.from_mesh(me); uvl = bm.loops.layers.uv.active; cl = bm.loops.layers.float_color.new('Color'); dl = bm.verts.layers.deform.new(); bm.verts.ensure_lookup_table()
        for v in bm.verts:
            o = np.argsort(-bw[v.index])[:4]; t = bw[v.index][o].sum()
            for k in o:
                if bw[v.index][k] / t > .03: v[dl][int(k)] = float(bw[v.index][k] / t)
        for f in bm.faces:
            f.material_index = 0
            for l in f.loops: l[cl] = (1, 1, 1, 1)
        mats = ['govde_' + s.id] + sorted({x[2] for x in s.hard}); nb = len(bm.verts)
        for vs, fs, mat, bone, c, sm, uk in s.hard:
            q = [bm.verts.new(V(p)) for p in vs]; per = isinstance(c, list)
            for i, v in enumerate(q):
                b = bone(vs[i]) if callable(bone) else bone
                for bn, wt in (b if isinstance(b, list) else [(b, 1)]): v[dl][s.names.index(bn)] = wt
            for fi in fs:
                try: f = bm.faces.new([q[i] for i in fi])
                except ValueError: continue
                f.material_index = mats.index(mat); f.smooth = sm
                for l, i in zip(f.loops, fi): l[cl] = (*lin(c[i] if per else c), 1); l[uvl].uv = (vs[i][0] * uk + vs[i][1] * uk, vs[i][2] * uk)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3]); bm.normal_update(); bm.verts.index_update(); tree = bvhtree.BVHTree.FromBMesh(bm); rnd = random.Random(1); dirs = [V((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized() for _ in range(28)]; cache = {}
        for f in bm.faces:
            if f.material_index == 0 or mats[f.material_index] in ('goz', 'kor'): continue
            for l in f.loops:
                v = l.vert
                if v not in cache:
                    nn = v.normal; p = v.co + nn * .02; t = hh = 0
                    for d in dirs:
                        w = d.dot(nn)
                        if w > .05: t += w; r = tree.ray_cast(p, d, .7); hh += w * (1 - r[3] / .7 * .7) if r[0] is not None else 0
                    cache[v] = max(.45, 1 - hh / max(t, .01) * .75)
                k = cache[v]; c = l[cl]; l[cl] = (c[0] * k, c[1] * k, c[2] * k, 1)
        mo = bpy.data.meshes.new(s.id); bm.to_mesh(mo); bm.free(); bpy.data.objects.remove(ob); o2 = bpy.data.objects.new(s.id, mo); bpy.context.collection.objects.link(o2)
        for i, n in enumerate(mats):
            mt = bpy.data.materials.new(n); mo.materials.append(mt); mt.use_nodes = True; mt.use_backface_culling = n not in ('tuy', 'zar'); b = mt.node_tree.nodes['Principled BSDF']
            if i == 0:
                nt = mt.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = ic; nt.links.new(t.outputs[0], b.inputs['Base Color']); t2 = nt.nodes.new('ShaderNodeTexImage'); t2.image = inn; inn.colorspace_settings.name = 'Non-Color'; nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t2.outputs[0], nm.inputs['Color']); nt.links.new(nm.outputs[0], b.inputs['Normal']); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = 0
                if ie: t3 = nt.nodes.new('ShaderNodeTexImage'); t3.image = ie; nt.links.new(t3.outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1
            else: at = mt.node_tree.nodes.new('ShaderNodeVertexColor'); at.layer_name = 'Color'; mt.node_tree.links.new(at.outputs[0], b.inputs['Base Color']); b.inputs['Metallic'].default_value = .8 if n in ('tunc', 'altin') else 0; b.inputs['Roughness'].default_value = .4
        for n in s.names: o2.vertex_groups.new(name=n)
        arm = bpy.data.armatures.new('iskelet'); ao_ = bpy.data.objects.new('iskelet', arm); bpy.context.collection.objects.link(ao_); bpy.context.view_layer.objects.active = ao_; bpy.ops.object.mode_set(mode='EDIT')
        for n, (hd, tl, pa) in s.bones.items():
            e = arm.edit_bones.new(n); e.head = hd; e.tail = tl
            if pa: e.parent = arm.edit_bones[pa]
        bpy.ops.object.mode_set(mode='OBJECT'); o2.parent = ao_; md = o2.modifiers.new('a', 'ARMATURE'); md.object = ao_; mo.color_attributes.active_color_index = 0; mo.color_attributes.render_color_index = 0
        for o in bpy.data.objects: o.select_set(o in (o2, ao_))
        out = os.path.join(MODELS, model or s.id); os.makedirs(out, exist_ok=True); fp = f'{out}/{model or s.id}.glb'
        bpy.ops.export_scene.gltf(filepath=fp, export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_skins=True, export_image_format='JPEG', export_jpeg_quality=88, export_tangents=True)
        nt_ = sum(len(p.vertices) - 2 for p in mo.polygons); bb = np.array([v.co for v in mo.vertices]); print(s.id, 'üçgen', nt_, 'gövde', tri, 'KB', os.path.getsize(fp) // 1024, 'boy %.2f' % (bb[:, 2].max() - bb[:, 2].min()), 'hi', len(fc)); s.ob = o2; s.tris = nt_; s.kb = os.path.getsize(fp) // 1024; return o2
    def _cells(s, p, sz):
        r = np.random.default_rng(5); q = p[r.permutation(len(p))]; k = np.floor(q / (sz * .92)).astype(int); _, i = np.unique(k, axis=0, return_index=True); c = q[np.sort(i)]; T = cKDTree(c); keep = np.ones(len(c), bool)
        for a, b in sorted(T.query_pairs(sz * .62)): keep[b] = keep[b] and not keep[a]
        return c[keep]
def onizle(path, out, acilar=(35, 205), W=520, H=620, orn=14):
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = orn; sc.cycles.use_denoising = False; sc.render.resolution_x = W; sc.render.resolution_y = H; sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.32, .36, .48, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .9
    ob = [o for o in bpy.data.objects if o.type == 'MESH']; pts = np.array([o.matrix_world @ v.co for o in ob for v in o.data.vertices]); c = (pts.min(0) + pts.max(0)) / 2; r = np.linalg.norm(pts.max(0) - pts.min(0)) / 2
    l = bpy.data.objects.new('g', bpy.data.lights.new('g', 'SUN')); l.data.energy = 4.2; l.data.color = (1, .86, .68); l.data.angle = .1; l.rotation_euler = (math.radians(50), 0, math.radians(40)); sc.collection.objects.link(l)
    cam = bpy.data.objects.new('k', bpy.data.cameras.new('k')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'; cam.data.ortho_scale = r * 1.95; ims = []
    for i, a in enumerate(acilar):
        a = math.radians(a - 90); e = math.radians(18); d = V((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))); cam.location = V(c) + d * r * 4; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); l.rotation_euler = (math.radians(50), 0, a + math.radians(90 - 35)); sc.render.filepath = f'{out}_{i}.png'; bpy.ops.render.render(write_still=True); ims.append(Image.open(f'{out}_{i}.png').convert('RGB'))
    I = Image.new('RGB', (W * len(ims), H)); [I.paste(im, (W * i, 0)) for i, im in enumerate(ims)]; I.save(out + '.jpg', quality=88); [os.remove(f'{out}_{i}.png') for i in range(len(ims))]
