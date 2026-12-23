#!/usr/bin/env python3
# Edin — Kıyı yapılarını ve nesnelerini Blender (bpy) ile modeller, köşe rengine ortam gölgesi (AO) işler, GLB yazar.
# Tripo modelleri gelene kadar kullanılır: godot/assets/models/<id>/<id>.glb varsa oyun onu tercih eder.
#   python3.13 -m venv v && v/bin/pip install bpy==5.3.1 && v/bin/python godot/tools/art/make_props.py [ad ...]
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Matrix, noise, bvhtree
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'props')); os.makedirs(OUT, exist_ok=True)
MATS = {}; R = random.Random(5)
UVS = {'kerpic': 3.2, 'sirli': 2.4, 'tas': 3.0, 'kaya': 4.0, 'ahsap': 1.6, 'govde': 1.6, 'tunc': 1.2, 'patika': 3.0, 'bez': 1, 'hasir': 1.4, 'kor': 1, 'portal': 1, 'yaprak': 1, 'altin': 1.2, 'kil': 1.2, 'koyu': 2}
def mat(n):
    if n not in MATS: MATS[n] = bpy.data.materials.new(n)
    return MATS[n]
class B:   # küçük model kurucusu: bmesh parçaları malzeme adıyla biriktirir (z yukarı, ileri = −y → glTF +z)
    def __init__(s): s.me = bmesh.new(); s.mats = []; s.uv = s.me.loops.layers.uv.new('UVMap'); s.fixed = set(); s.tag = s.me.faces.layers.int.new('fix'); s.sm = s.me.faces.layers.int.new('sm')
    def mi(s, n):
        if n not in s.mats: s.mats.append(n)
        return s.mats.index(n)
    def _fin(s, faces, m, smooth=False, fixed=False):
        i = s.mi(m)
        for f in faces: f.material_index = i; f.smooth = smooth; f[s.tag] = 1 if fixed else 0
        return faces
    def box(s, c, d, m, rot=(0, 0, 0), bev=.04, sub=0, jit=0.0, taper=1.0):
        t = bmesh.new(); bmesh.ops.create_cube(t, size=1)
        for v in t.verts:
            k = taper if v.co.z > 0 else 1; v.co = Vector((v.co.x * d[0] * k, v.co.y * d[1] * k, v.co.z * d[2]))
        if sub: bmesh.ops.subdivide_edges(t, edges=t.edges[:], cuts=sub, use_grid_fill=True)
        if bev: bmesh.ops.bevel(t, geom=[e for e in t.edges if e.is_manifold and e.calc_face_angle(0) > .5], offset=bev, segments=1, affect='EDGES')
        if jit:
            o = Vector((R.random() * 99,) * 3)
            for v in t.verts: v.co += noise.noise_vector(v.co * 1.3 + o) * jit
        s._merge(t, m, Matrix.Translation(c) @ euler(rot)); return s
    def _merge(s, t, m, M, smooth=False):
        mp = {v: s.me.verts.new(M @ v.co) for v in t.verts}; fs = []
        for f in t.faces:
            try: fs.append(s.me.faces.new([mp[v] for v in f.verts]))
            except ValueError: pass
        s._fin(fs, m, smooth); t.free()
    def lathe(s, prof, m, c=(0, 0, 0), n=12, rot=(0, 0, 0), smooth=True, sc=(1, 1, 1)):   # prof: [(r, z)]
        M = Matrix.Translation(c) @ euler(rot) @ Matrix.Diagonal((*sc, 1)); rings = []
        for r, z in prof: rings.append([s.me.verts.new(M @ Vector((math.cos(a / n * math.tau) * r, math.sin(a / n * math.tau) * r, z))) for a in range(n)])
        fs = []
        for a, b in zip(rings, rings[1:]):
            for i in range(n): fs.append(s.me.faces.new([a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]]))
        for ring, fl in ((rings[0], True), (rings[-1], False)): fs.append(s.me.faces.new(ring[::-1] if fl else ring))
        s._fin(fs, m, smooth); return s
    def tube(s, pts, rad, m, n=8, smooth=True, cap=True, flat=1.0):
        pts = [Vector(p) for p in pts]; rings = []; up = Vector((0, 0, 1)); side = None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if side is None: side = d.cross(up if abs(d.z) < .9 else Vector((1, 0, 0))).normalized()
            side = (side - d * side.dot(d)).normalized(); w = d.cross(side); r = rad(i / (len(pts) - 1)) if callable(rad) else rad
            rings.append([s.me.verts.new(p + side * math.cos(a / n * math.tau) * r + w * math.sin(a / n * math.tau) * r * flat) for a in range(n)])
        fs = []
        for a, b in zip(rings, rings[1:]):
            for i in range(n): fs.append(s.me.faces.new([a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]]))
        if cap: fs.append(s.me.faces.new(rings[0])); fs.append(s.me.faces.new(rings[-1][::-1]))
        s._fin(fs, m, smooth); return s
    def ico(s, c, r, m, sub=2, amp=.25, freq=.9, sc=(1, 1, 1), flatten=0.0, smooth=False, cuts=0):
        t = bmesh.new(); bmesh.ops.create_icosphere(t, subdivisions=sub, radius=1); o = Vector((R.random() * 50, R.random() * 50, R.random() * 50))
        pl = [Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, .7))).normalized() for _ in range(cuts)]; lim = [R.uniform(.55, .88) for _ in pl]
        for v in t.verts:
            for p, l in zip(pl, lim):
                q = v.co.dot(p)
                if q > l: v.co -= p * (q - l)
            v.co *= 1 + noise.noise(v.co * freq * 1.6 + o) * amp + noise.noise(v.co * freq * 4 + o) * amp * .3
            if v.co.z < -flatten: v.co.z = -flatten + (v.co.z + flatten) * .15
        s._merge(t, m, Matrix.Translation(c) @ Matrix.Diagonal((r * sc[0], r * sc[1], r * sc[2], 1)), smooth); return s
    def quad(s, vs, uvs, m, smooth=False):
        f = s.me.faces.new([s.me.verts.new(v) for v in vs]); s._fin([f], m, smooth, True)
        for l, u in zip(f.loops, uvs): l[s.uv].uv = u
        return s
    def out(s, name, ao=True, aodist=2.2, tint=None, ground=True):
        bm = s.me; bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if not f[s.tag]]); bm.normal_update()
        for f in bm.faces:   # kutu izdüşümü (metre ölçekli)
            if f[s.tag]: continue
            k = 1 / UVS.get(s.mats[f.material_index], 2); n = f.normal; a = max(range(3), key=lambda i: abs(n[i]))
            for l in f.loops:
                p = l.vert.co; u = (p.y, p.z) if a == 0 else ((p.x, p.z) if a == 1 else (p.x, p.y)); l[s.uv].uv = (u[0] * k, u[1] * k)
        col = bm.loops.layers.float_color.new('Color'); tree = bvhtree.BVHTree.FromBMesh(bm); rnd = random.Random(1); dirs = []
        while len(dirs) < 40:
            v = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))
            if .1 < v.length < 1: dirs.append(v.normalized())
        cache = {}
        for f in bm.faces:
            for l in f.loops:
                nn = l.vert.normal if f.smooth else f.normal; key = (l.vert.index if l.vert.index >= 0 else id(l.vert), round(nn.x, 2), round(nn.y, 2), round(nn.z, 2), tuple(round(q, 3) for q in l.vert.co))
                if key not in cache:
                    p = l.vert.co + nn * .02 + (f.calc_center_median() - l.vert.co) * .04; hit = 0; tot = 0
                    for d in dirs:
                        w = d.dot(nn)
                        if w <= .05: continue
                        tot += w; h = tree.ray_cast(p, d, aodist)
                        if h[0] is not None: hit += w * (1 - h[3] / aodist * .6)
                        elif ground and d.z < -.02 and p.z + d.z * aodist < 0: hit += w * .75
                    cache[key] = max(.32, 1 - hit / max(tot, .01) * .95) if ao else 1.0
                a = cache[key]; t = tint(l.vert.co) if tint else 1.0; l[col] = (a * t, a * t, a * t, 1)
        me = bpy.data.meshes.new(name); bm.to_mesh(me)
        for m in s.mats: me.materials.append(mat(m))
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        me.color_attributes.active_color = me.color_attributes['Color']
        bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb', export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_tangents=False, export_animations=False)
        print(f'{name:14s} üçgen {sum(len(p.vertices) - 2 for p in me.polygons):6d}  {os.path.getsize(f"{OUT}/{name}.glb") // 1024} KB', flush=True); bpy.data.objects.remove(ob); bm.free()
def euler(r): return Matrix.Rotation(r[2], 4, 'Z') @ Matrix.Rotation(r[1], 4, 'Y') @ Matrix.Rotation(r[0], 4, 'X')

def crenel(b, w, d, z, n, m, size=.9, h=.9, skip=.0):   # basamaklı mazgallar
    for side in range(4):
        L = w if side % 2 == 0 else d; k = n
        for i in range(k):
            if R.random() < skip: continue
            t = (i + .5) / k * L - L / 2; o = (d if side % 2 == 0 else w) / 2 - .3
            x, y = [(t, -o), (o, t), (t, o), (-o, t)][side]
            dd = (size, .55) if side % 2 == 0 else (.55, size)
            b.box((x, y, z + h * .25), (dd[0], dd[1], h * .5), m, bev=.03); b.box((x, y, z + h * .7), (dd[0] * .55, dd[1], h * .45), m, bev=.03)

def zigurat():
    b = B(); tiers = [(46, 11, 0), (33, 9, 11), (21, 7.5, 20)]
    for i, (w, h, z) in enumerate(tiers):
        top = w - h * .32
        b.box((0, 0, z + h / 2), (w, w, h), 'kerpic', bev=.35, sub=5, jit=.16, taper=top / w)
        n = 9 - i * 2   # payandalar
        for s in range(4):
            for k in range(n):
                t = ((k + .5) / n - .5) * (w - 3)
                if s == 0 and abs(t) < 4.6 - i * .6: continue
                o = w / 2 - h * .07; ang = s * math.pi / 2; x, y = t, -o; c, q = math.cos(ang), math.sin(ang)
                b.box((x * c - y * q, x * q + y * c, z + h * .47), (1.5, 1.0, h * .94), 'kerpic', rot=(0, 0, ang), bev=.08, taper=.9)
        b.box((0, 0, z + h - .25), (top + .9, top + .9, .7), 'sirli' if i else 'tas', bev=.1); crenel(b, top + .7, top + .7, z + h + .1, 13 - i * 3, 'kerpic', 1.1, 1.3, .16)
        b.box((0, 0, z + h * .62), (w - h * .32 * .62 + .5, w - h * .32 * .62 + .5, .55), 'sirli', bev=.05)
    zt = 27.5   # tepe tapınağı
    b.box((0, 0, zt + 2.6), (9.4, 8.4, 5.2), 'sirli', bev=.12, taper=.95); b.box((0, 0, zt + 5.35), (10, 9, .5), 'altin', bev=.08); crenel(b, 9.6, 8.6, zt + 5.6, 6, 'sirli', .9, 1.1)
    b.box((0, -4.15, zt + 1.7), (2.5, .5, 3.4), 'koyu', bev=0); b.box((0, -4.35, zt + 3.6), (3.4, .5, .5), 'altin', bev=.05)
    for s in (-1, 1): b.box((s * 1.6, -4.35, zt + 1.7), (.5, .5, 3.5), 'altin', bev=.05)
    def stair(y0, z0, y1, z1, w, n):
        for i in range(n):
            t = i / n; y = y0 + (y1 - y0) * t; z = z0 + (z1 - z0) * (i + 1) / n; b.box((0, (y + y1) / 2, (z + z0) / 2 if False else z - (z1 - z0) / n), (w, abs(y1 - y), (z1 - z0) / n * 2), 'tas', bev=0)
        L = math.hypot(y1 - y0, z1 - z0); an = math.atan2(z1 - z0, y1 - y0)
        for s in (-1, 1): b.box((s * (w / 2 + .5), (y0 + y1) / 2, (z0 + z1) / 2 + .1), (1.0, L + .6, 1.7), 'kerpic', rot=(an, 0, 0), bev=.08); b.box((s * (w / 2 + .5), (y0 + y1) / 2, (z0 + z1) / 2 + 1.05), (1.15, L + .6, .25), 'sirli', rot=(an, 0, 0), bev=.03)
    stair(-31, 0, -21.4, 11.2, 7, 26); stair(-21, 11.2, -14.6, 20.2, 5.4, 20); stair(-14.4, 20.2, -8.4, 27.6, 4.2, 16)
    for s in (-1, 1):
        b.box((s * 5.2, -31, 1.1), (1.8, 1.8, 2.2), 'kerpic', bev=.1); b.lathe([(.35, 2.2), (.3, 2.6), (.75, 3.0), (.85, 3.3), (.6, 3.25)], 'tunc', (s * 5.2, -31, 0)); b.ico((s * 5.2, -31, 3.25), .5, 'kor', 1)
    for i in range(26):   # dökülen tuğla yığınları
        a = R.uniform(0, math.tau); r = R.uniform(23.6, 26); x, y = max(-24.5, min(24.5, math.cos(a) * r * 1.3)), max(-24.5, min(24.5, math.sin(a) * r * 1.3))
        if abs(x) < 6 and y < 0: continue
        b.box((x, y, .2), (R.uniform(.5, 1.6), R.uniform(.5, 1.2), R.uniform(.4, .9)), 'kerpic', rot=(R.uniform(-.4, .4), R.uniform(-.4, .4), a), bev=.06)
    b.out('zigurat', aodist=6)

def ruh_kapisi():
    b = B()
    for s in (-1, 1):
        x = s * 4.6
        b.box((x, 0, 5), (3.4, 3.2, 10), 'sirli', bev=.1, taper=.93); b.box((x, 0, .55), (3.9, 3.7, 1.1), 'tas', bev=.1); b.box((x, 0, 10.1), (3.7, 3.5, .5), 'altin', bev=.06)
        crenel(b, 3.4, 3.2, 10.3, 3, 'sirli', .75, 1.1)
        for z in (2.9, 5.4, 7.9):   # altın aslan kabartmaları
            y = -1.62 + z * .011
            b.box((x, y, z - 1.0), (3.3, .1, .16), 'altin', bev=0); b.ico((x - s * .1, y - .06, z), .5, 'altin', 2, .06, sc=(1.35, .3, .72), smooth=True); b.ico((x - s * .85, y - .12, z + .34), .36, 'altin', 2, .1, sc=(1, .5, 1.05), smooth=True)
            for lx in (-.45, -.2, .3, .52): b.box((x - s * lx, y - .04, z - .55), (.14, .16, .62), 'altin', bev=.03)
            b.tube([(x + s * .6, y - .05, z + .1), (x + s * .95, y - .08, z + .35), (x + s * .85, y - .08, z + .75)], .06, 'altin', 6)
        b.lathe([(.5, 0), (.42, .3), (.2, .6), (.2, 1.5), (.7, 1.95), (.82, 2.3), (.6, 2.25)], 'tunc', (s * 3.0 + s * 3.9, -2.9, 0), 12); b.ico((s * 6.9, -2.9, 2.25), .5, 'kor', 1)
    n = 14; r0 = 2.95; r1 = 4.6; zc = 6.6      # kemer
    for i in range(n):
        a = math.pi * (i + .5) / n; b.box((math.cos(a) * (r0 + r1) / 2, 0, zc + math.sin(a) * (r0 + r1) / 2), (r1 - r0, 2.6, math.pi * (r0 + r1) / 2 / n * 1.02), 'altin' if i % 2 else 'sirli', rot=(0, -a, 0), bev=.04)
    b.box((0, .1, 11.3), (6.6, 2.4, 1.6), 'sirli', bev=.08); b.box((0, .1, 12.2), (7, 2.8, .4), 'altin', bev=.05); crenel(b, 6.4, 2.4, 12.4, 4, 'sirli', .8, 1.0)
    b.lathe([(.0, -.1), (1.0, -.1), (1.0, .1), (.0, .1)], 'altin', (0, -1.25, 11.3), 24, rot=(math.pi / 2, 0, 0), smooth=False)
    for i in range(8): a = i / 8 * math.tau; b.box((math.cos(a) * .62, -1.42, 11.3 + math.sin(a) * .62), (.75, .08, .16), 'sirli', rot=(0, -a, 0), bev=0)
    for i in range(3): b.box((0, -.4 - i * .1, .1 + i * .12), (6.2 - i * .3, 5.2 - i * .9, .24), 'tas', bev=.05)
    M = 24; pts = [(math.cos(math.pi * i / M) * 2.98, zc + math.sin(math.pi * i / M) * 2.98) for i in range(M + 1)]     # geçit yüzeyi
    for i in range(M):
        (x0, z0), (x1, z1) = pts[i], pts[i + 1]; b.quad([(x0, .25, z0), (x1, .25, z1), (x1, .25, .3), (x0, .25, .3)], [(x0 / 6 + .5, z0 / 10), (x1 / 6 + .5, z1 / 10), (x1 / 6 + .5, 0), (x0 / 6 + .5, 0)], 'portal')
    b.out('ruh_kapisi', aodist=2.5)

def lamassu():
    b = B(); m = 'tas'
    b.box((0, 0, .5), (4.6, 8.2, 1.0), m, bev=.15, jit=.08, sub=2)
    b.tube([(0, 3.1, 4.6), (0, 2.0, 5.0), (0, 0, 4.8), (0, -1.5, 5.2), (0, -2.4, 6.0)], lambda t: 1.35 + .5 * math.sin(t * 3.1), m, 14, flat=1.15)
    for x, y, l in ((-.95, -2.3, 0), (.95, -1.6, 0), (-.95, 2.5, .2), (.95, 3.1, .2)):
        b.tube([(x, y, 4.4), (x, y - .1, 3.2), (x, y + l, 2.2), (x, y, 1.2)], lambda t: .78 - .38 * t, m, 10); b.box((x, y - .15, 1.2), (.95, 1.2, .5), m, bev=.12)
    b.ico((0, -2.9, 7.7), 1.15, m, 2, .05, sc=(1, 1.05, 1.15), smooth=True)                        # baş
    for c in range(5): b.tube([(-.62 + c * .31, -3.62 + abs(c - 2) * .16, 7.45), (-.56 + c * .28, -3.95 + abs(c - 2) * .14, 6.6), (-.44 + c * .22, -3.9 + abs(c - 2) * .1, 5.4 + abs(c - 2) * .25)], lambda t: .2 * (1 + .22 * math.sin(t * 26)) * (1 - t * .35), m, 8)
    b.box((0, -3.95, 7.42), (.62, .3, .14), m, bev=.05)
    for s in (-1, 1): b.ico((s * .5, -3.72, 7.55), .3, m, 1, .05, smooth=True); b.ico((s * 1.12, -2.9, 7.6), .3, m, 1, .1, sc=(.6, 1, 1.2), smooth=True)     # kıvırcık sakal
    b.box((0, -4.05, 7.85), (.32, .4, .62), m, bev=.1)
    for s in (-1, 1): b.ico((s * .46, -3.9, 8.05), .17, 'koyu', 1, 0, smooth=True); b.box((s * .46, -3.95, 8.33), (.55, .2, .13), m, bev=.03)
    b.lathe([(1.12, 8.5), (1.2, 9.0), (1.1, 9.9), (.75, 10.3), (0.01, 10.4)], m, (0, -2.85, 0), 16)
    for z in (8.8, 9.3): 
        for s in (-1, 1): b.tube([(s * .15, -4.0, z), (s * .8, -3.9, z + .05), (s * 1.25, -3.2, z + .2), (s * 1.2, -2.6, z + .55)], lambda t: .17 * (1 - t * .7), m, 7)
    for k in range(8):        # sağlam kanat (sol)
        L = 6.6 - k * .6; b.box((-1.75, .1 + L * .36, 8.6 - k * .55), (.26, L, .56), m, rot=(.42 - k * .045, 0, 0), bev=.08)
    b.box((1.7, -.6, 6.0), (.5, 1.6, 1.6), m, rot=(.3, 0, 0), bev=.1, sub=2, jit=.25)      # kırık kök
    b.tube([(0, 3.6, 4.9), (0, 4.3, 4.2), (.1, 4.4, 2.6), (.1, 4.5, 1.4)], lambda t: .24 + .12 * t, m, 7)
    for i in range(9): b.ico((R.uniform(-3, 3), R.choice((-1, 1)) * R.uniform(3.6, 5), .1), R.uniform(.25, .7), m, 1, .3, cuts=4)
    b.out('lamassu', aodist=2.5)
    b = B()
    for k in range(7): L = 4.8 - k * .5; b.box((k * .5 - 1.4, L * .3 - .6, .3 + .05 * k), (.56, L, .34), m, rot=(.06, .16, -.05 * k), bev=.08)
    for i in range(6): b.ico((R.uniform(-1.8, 1.8), R.uniform(-2, 2), 0), R.uniform(.2, .5), m, 1, .3, cuts=4)
    b.out('kirik_kanat')

def walls(b, w, d, h, t, door=None, ruin=0.0, m='kerpic', win=True):
    def seg(x0, y0, x1, y1, dr):
        L = math.hypot(x1 - x0, y1 - y0); n = max(2, int(L / .85)); an = math.atan2(y1 - y0, x1 - x0)
        for i in range(n):
            tt = (i + .5) / n; x, y = x0 + (x1 - x0) * tt, y0 + (y1 - y0) * tt; hh = h
            if ruin: hh = h * max(.18, 1 - ruin * (.55 + .75 * noise.noise(Vector((x * .5, y * .5, ruin * 7))) + .25 * R.random()))
            if dr and abs(tt - .5) * L < .85:
                if hh > h * .82 and not ruin: b.box((x, y, h * .87), (L / n + .02, t, h * .26), m, rot=(0, 0, an), bev=.0)
                continue
            b.box((x, y, hh / 2), (L / n + .015, t * (1 + R.uniform(-.03, .03)), hh), m, rot=(0, 0, an), bev=0 if not ruin else .05)
    a, c = w / 2 - t / 2, d / 2 - t / 2
    seg(-a, -c, a, -c, door == 0); seg(a, -c, a, c, door == 1); seg(a, c, -a, c, door == 2); seg(-a, c, -a, -c, door == 3)
def beams(b, w, d, h, n, r=.1):
    for i in range(n): x = (i + .5) / n * w - w / 2; b.tube([(x, -d / 2 - .45, h), (x, d / 2 + .45, h)], r, 'govde', 7)
def jar(b, x, y, s=1, z=0): b.lathe([(.12 * s, 0), (.3 * s, .18 * s), (.36 * s, .45 * s), (.26 * s, .75 * s), (.14 * s, .86 * s), (.2 * s, .96 * s), (.13 * s, .95 * s)], 'kil', (x, y, z), 12)
def evler():
    b = B(); walls(b, 7, 7, 3.4, .55, 0); beams(b, 6.6, 6.6, 3.2, 7); b.box((0, 0, 3.5), (6.9, 6.9, .32), 'patika', bev=.05); crenel(b, 7, 7, 3.6, 5, 'kerpic', .8, .7, .08)
    b.box((0, -3.3, 1.35), (1.5, .3, 2.7), 'koyu', bev=0); b.box((0, -3.62, 2.85), (2.1, .22, .26), 'ahsap', bev=.03)
    for s in (-1, 1): b.box((s * .93, -3.6, 1.35), (.2, .2, 2.75), 'ahsap', bev=.03); b.box((s * 2.3, -3.56, 1.9), (.75, .1, .8), 'koyu', bev=0); b.box((s * 2.3, -3.6, 1.42), (1, .22, .14), 'ahsap', bev=.02)
    b.box((0, -3.56, 3.05), (6.95, .1, .22), 'sirli', bev=0)
    b.quad([(-1.9, -3.7, 2.95), (1.9, -3.7, 2.95), (1.9, -5.4, 2.35), (-1.9, -5.4, 2.35)], [(0, 1), (1, 1), (1, 0), (0, 0)], 'bez')
    for s in (-1, 1): b.tube([(s * 1.85, -5.35, 0), (s * 1.85, -5.35, 2.4)], .06, 'ahsap', 6)
    jar(b, 2.7, -4.2, 1.1); jar(b, 3.2, -3.95, .8); jar(b, -2.8, -4.2, .95); b.out('ev')
    b = B(); walls(b, 7.4, 6.4, 3.2, .55, 0, .55)
    for i in range(4): b.tube([(-2.4 + i * 1.5, -2.6, 2.6 - i * .5), (-2.1 + i * 1.5, 2.6, .5 + .3 * i)], .11, 'govde', 7)
    b.box((1, .4, 1.1), (2.8, 3.2, .1), 'hasir', rot=(.35, .2, .2), bev=0); rubble(b, 14, 4); jar(b, -2.6, -4, .9); b.out('harabe_a')
    b = B(); walls(b, 8.4, 6.8, 1.9, .55, 0, .75)
    for y in (-2, .4): b.box((.6, y, .5), (.5, 2.2, 1.0), 'kerpic', bev=.06)
    b.tube([(-3.4, -3.8, .3), (2.6, 1.6, 1.2)], .17, 'govde', 8); rubble(b, 18, 4.4); jar(b, -1.9, 1.2, .9); jar(b, -1.3, 1.6, .7); b.out('harabe_b')
    b = B(); walls(b, 7.2, 6.2, 3.3, .55, 0, .42); beams(b, 3, 6, 3.05, 4); b.box((-.2, 1.2, 3.3), (3.4, 3.6, .28), 'patika', bev=.05, jit=.1, sub=2)
    b.quad([(-.9, -3.25, 2.5), (.9, -3.25, 2.5), (.9, -3.32, .8), (-.9, -3.32, .8)], [(0, 1), (1, 1), (1, 0), (0, 0)], 'hasir')
    b.lathe([(.95, 0), (.98, .4), (.75, .95), (.3, 1.2), (.24, 1.35)], 'kil', (4.7, -2.2, 0), 14); b.box((4.7, -3.12, .4), (.5, .2, .5), 'koyu', bev=0); rubble(b, 10, 4.2); b.out('harabe_c')
def rubble(b, n, r, m='kerpic'):
    for i in range(n): a = R.uniform(0, math.tau); q = r * R.uniform(.65, 1.15); b.box((math.cos(a) * q, math.sin(a) * q, .1), (R.uniform(.25, .6), R.uniform(.2, .4), R.uniform(.18, .32)), m, rot=(R.uniform(-.5, .5), R.uniform(-.5, .5), a), bev=.03)

def nesneler():
    # sütunlar
    b = B(); b.box((0, 0, .25), (1.5, 1.5, .5), 'tas', bev=.08); b.lathe([(.55, .5), (.5, .9), (.47, 4.2), (.52, 4.4)], 'tas', n=14); b.lathe([(.53, 1.6), (.53, 2.15)], 'sirli', n=14); b.lathe([(.55, 3.4), (.55, 3.6)], 'altin', n=14)
    for i in range(10): a = i / 10 * math.tau; b.tube([(math.cos(a) * .42, math.sin(a) * .42, 4.3), (math.cos(a) * .7, math.sin(a) * .7, 4.95), (math.cos(a) * 1.05, math.sin(a) * 1.05, 5.05)], lambda t: .16 * (1 - t * .5), 'altin' if i % 2 else 'tas', 6)
    b.box((0, 0, 5.25), (1.5, 1.5, .35), 'tas', bev=.06); b.out('sutun')
    b = B(); b.box((0, 0, .25), (1.5, 1.5, .5), 'tas', bev=.08, jit=.05, sub=1); b.lathe([(.55, .5), (.5, .9), (.48, 1.9), (.3, 2.2)], 'tas', n=14); b.lathe([(.53, 1.2), (.53, 1.6)], 'sirli', n=14)
    b.lathe([(.48, 0), (.48, 2.2), (.35, 2.4)], 'tas', (1.0, .5, .45), 14, rot=(0, math.pi / 2 - .05, .5)); rubble(b, 8, 1.6, 'tas'); b.out('sutun_kirik')
    # kamp ateşi, kütük, çadır
    b = B()
    for i in range(12): a = i / 12 * math.tau; b.ico((math.cos(a) * .85, math.sin(a) * .85, .1), R.uniform(.17, .25), 'kaya', 1, .2, cuts=3)
    for i in range(6): a = i / 6 * math.tau + .3; b.tube([(math.cos(a) * .6, math.sin(a) * .6, .06), (math.cos(a) * .05, math.sin(a) * .05, .5)], .075, 'ahsap', 7)
    b.ico((0, 0, .1), .42, 'kor', 1, .2, sc=(1, 1, .35))
    for i in range(3): a = i / 3 * math.tau + .5; b.tube([(math.cos(a) * 1.0, math.sin(a) * 1.0, 0), (0, 0, 1.75)], .035, 'tunc', 6)
    b.tube([(0, 0, 1.7), (0, 0, 1.25)], .015, 'tunc', 5); b.lathe([(.1, .75), (.3, .85), (.34, 1.05), (.25, 1.2), (.29, 1.25), (.2, 1.24)], 'kil', n=14); b.out('kamp_atesi')
    b = B(); b.tube([(-.9, 0, .24), (.9, 0, .26)], .25, 'govde', 10); b.out('kutuk')
    b = B(); H = 2.3
    for s in (-1, 1): b.quad([(-1.9, s * 1.8, .05), (1.9, s * 1.8, .05), (1.7, 0, H), (-1.7, 0, H)][::s], [(0, 0), (1.6, 0), (1.6, 1), (0, 1)][::s], 'bez')
    for x in (-1.75, 1.75):
        for s in (-1, 1): b.tube([(x, s * 1.9, 0), (x, -s * .15, H + .25)], .05, 'ahsap', 6)
    b.tube([(-2, 0, H + .02), (2, 0, H + .02)], .05, 'ahsap', 6); b.box((0, 0, .06), (3, 2.2, .08), 'hasir', bev=0); jar(b, 2.3, 1.4, .8); b.out('cadir')
    # sandık (gövde + kapak ayrı: açılır)
    for part in ('sandik', 'sandik_kapak'):
        b = B()
        if part == 'sandik':
            b.box((0, 0, .32), (1.2, .74, .6), 'ahsap', bev=.03)
            for x in (-.5, 0, .5): b.box((x, 0, .32), (.12, .79, .63), 'tunc', bev=.015)
            b.box((0, -.39, .55), (1.22, .05, .1), 'tunc', bev=.01); b.box((0, -.41, .5), (.22, .08, .26), 'altin', bev=.03)
            for x in (-.25, .25): b.ico((x, -.38, .3), .075, 'sirli', 1, 0, sc=(1, .5, 1), smooth=True)
        else:   # menteşe orijinde
            for x, m, k in [(0, 'ahsap', 0)] + [(q, 'tunc', .025) for q in (-.5, 0, .5)]:
                w = 1.2 if m == 'ahsap' else .12; b.tube([(x - w / 2, -.37, 0), (x + w / 2, -.37, 0)], .37 + k, m, 16, smooth=False)
            for v in b.me.verts:
                if v.co.z < 0: v.co.z = 0
        b.out(part, ground=part == 'sandik')
    # sunak, tablet, küp, örs, tezgâh, sancak, köprü, geçit, mağara, çalı
    b = B(); b.box((0, 0, .15), (2, 1.6, .3), 'tas', bev=.06); b.box((0, 0, .65), (1.5, 1.1, .8), 'kerpic', bev=.05); b.box((0, 0, 1.1), (1.75, 1.35, .18), 'tas', bev=.04); b.box((0, -.56, .65), (1.52, .05, .25), 'sirli', bev=0)
    b.lathe([(.1, 1.19), (.12, 1.27), (.36, 1.42), (.38, 1.46), (.28, 1.43)], 'altin', n=16); b.ico((0, 0, 1.42), .24, 'kor', 1, .2, sc=(1, 1, .5))
    for s in (-1, 1): b.lathe([(.12, 1.19), (.16, 1.25), (.05, 1.5), (.09, 1.62), (.01, 1.72)], 'kil', (s * .62, .1, 0), 10); jar(b, s * 1.25, .5, .55)
    b.out('sunak')
    b = B(); b.box((0, 0, .12), (1.0, .7, .25), 'tas', bev=.05); b.box((0, .02, .85), (.82, .2, 1.25), 'kil', rot=(-.14, 0, 0), bev=.07)
    for i in range(7):
        for j in range(5):
            if R.random() < .85: b.box((-.28 + j * .14, -.03 - .0 + (.85 + .5 - i * .15 - .85) * .14 - .075, .85 + .45 - i * .15), (.085, .03, .045), 'koyu', rot=(-.14, R.choice((0, .7, -.7)), 0), bev=0)
    b.out('tablet')
    b = B(); jar(b, 0, 0, 1.15); jar(b, .62, .25, .8); jar(b, -.4, .55, .65); b.out('kup')
    b = B(); b.lathe([(.42, 0), (.38, .55)], 'govde', n=10); b.box((0, 0, .72), (.95, .34, .24), 'tunc', bev=.05); b.box((0, 0, .58), (.45, .3, .15), 'tunc', bev=.03); b.lathe([(.12, 0), (.01, .42)], 'tunc', (.45, 0, .74), 8, rot=(0, math.pi / 2, 0))
    b.box((-1.5, .8, .5), (1.3, 1.1, 1.0), 'kerpic', bev=.06); b.ico((-1.5, .8, .98), .42, 'kor', 1, .2, sc=(1, 1, .3)); b.box((-1.5, 1.3, 1.6), (.8, .5, 1.6), 'kerpic', bev=.05, taper=.75)
    b.tube([(.1, .02, .87), (.5, .2, .92)], .025, 'ahsap', 6); b.box((.1, .02, .92), (.13, .3, .13), 'tunc', bev=.02); b.out('ors')
    b = B(); b.box((0, 0, .85), (2.4, 1.1, .1), 'ahsap', bev=.02)
    for x in (-1.05, 1.05):
        for y in (-.42, .42): b.box((x, y, .42), (.12, .12, .82), 'ahsap', bev=.02)
        b.tube([(x, .5, 0), (x, .5, 2.5)], .05, 'ahsap', 6); b.tube([(x, -.9, 0), (x, -.9, 2.1)], .05, 'ahsap', 6)
    b.quad([(-1.4, .65, 2.55), (1.4, .65, 2.55), (1.4, -1.15, 2.05), (-1.4, -1.15, 2.05)], [(0, 1), (1.4, 1), (1.4, 0), (0, 0)], 'bez'); jar(b, -.7, .1, .4, .9); jar(b, -.3, .2, .3, .9)
    b.lathe([(.05, .9), (.05, 1.3)], 'tunc', (.4, 0, 0), 6); b.box((.4, 0, 1.3), (.6, .03, .03), 'tunc', bev=0)
    for s in (-1, 1): b.lathe([(.01, 1.05), (.13, 1.1), (.12, 1.11)], 'tunc', (.4 + s * .27, 0, 0), 10)
    b.box((.9, .1, 1.0), (.4, .3, .22), 'hasir', bev=.03); b.out('tezgah')
    b = B(); b.box((0, 0, .15), (.7, .7, .3), 'tas', bev=.05); b.tube([(0, 0, .2), (0, 0, 5)], .07, 'ahsap', 8); b.tube([(-.75, 0, 4.6), (.75, 0, 4.6)], .045, 'ahsap', 6); b.lathe([(.01, -.05), (.3, -.04), (.3, .04), (.01, .05)], 'altin', (0, 0, 5.2), 14, rot=(math.pi / 2, 0, 0))
    for s in (1, -1): b.quad([(-.68, -.02 * s, 4.55), (.68, -.02 * s, 4.55), (.6, -.02 * s, 2.1), (-.6, -.02 * s, 2.1)][::s], [(0, 1), (1, 1), (1, 0), (0, 0)][::s], 'bez_kirmizi')
    b.out('sancak')
    b = B()
    for i in range(9): b.box((R.uniform(-.06, .06), -2.6 + i * .65, .12), (4.6, .56, .12), 'ahsap', rot=(0, R.uniform(-.02, .02), R.uniform(-.03, .03)), bev=.02)
    for s in (-1, 1):
        b.tube([(s * 2.1, -3, .02), (s * 2.1, 3, .02)], .15, 'govde', 8)
        for y in (-2.6, 2.6): b.tube([(s * 2.25, y, -.4), (s * 2.25, y, 1.0)], .09, 'ahsap', 7)
        b.tube([(s * 2.25, -2.6, .85), (s * 2.25, 0, .7), (s * 2.25, 2.6, .85)], .035, 'hasir', 6)
    b.out('kopru')
    b = B()
    for s in (-1, 1): b.box((s * 3.4, 0, 3), (1.8, 2, 6), 'kerpic', bev=.1, sub=2, jit=.12, taper=.88); b.box((s * 3.4, 0, 6.1), (2.1, 2.3, .4), 'tas', bev=.06)
    b.box((0, 0, 6.6), (9, 1.8, .9), 'kerpic', bev=.1, sub=2, jit=.1)
    for i in range(7): b.box((-2.1 + i * .7, 0, 2.7), (.62, .28, 5.3), 'ahsap', bev=.03)
    for z in (1.4, 3.9): b.box((0, -.2, z), (5, .18, .35), 'tunc', bev=.03)
    b.lathe([(.01, -.1), (.75, -.1), (.75, .1), (.01, .1)], 'altin', (0, -.35, 2.7), 18, rot=(math.pi / 2, 0, 0)); b.out('gecit')
    b = B()
    for i in range(11): a = math.pi * i / 10; b.ico((math.cos(a) * 2.5, .9 + R.uniform(-.3, .3), math.sin(a) * 2.6 + .1), R.uniform(1.0, 1.5), 'kaya', 2, .22, cuts=6)
    for i in range(6): b.ico((R.uniform(-2.4, 2.4), 2.6 + R.uniform(0, .8), R.uniform(.5, 2.8)), R.uniform(1.4, 1.9), 'kaya', 2, .22, cuts=6)
    b.box((0, 1.5, 1.4), (3.6, .3, 3.0), 'koyu', bev=0); b.out('magara', aodist=3)
    for k, (sc, f) in zip('abc', [((1, .85, .7), .15), ((1.1, .8, .95), .2), ((.8, 1, .6), .1)]): b = B(); b.ico((0, 0, .15), 1, 'kaya', 2 if k != 'a' else 3, .22, .8, sc, .35, cuts=9); b.out('kaya_' + k)
    b = B()
    for i in range(9): a = i / 9 * math.tau + R.uniform(-.3, .3); q = R.uniform(.35, .75); b.tube([(0, 0, 0), (math.cos(a) * q * .5, math.sin(a) * q * .5, .35), (math.cos(a) * q, math.sin(a) * q, R.uniform(.5, .9))], lambda t: .03 * (1 - t) + .008, 'ahsap', 4)
    for i in range(12): kart(b, (R.uniform(-.5, .5), R.uniform(-.5, .5), R.uniform(.02, .2)), R.uniform(.7, 1.05), R.uniform(0, 3.14), i % 3 and 0 or 1)
    b.out('cali', ao=False)
    # kaynaklar
    b = B()
    for i in range(6): kart(b, (R.uniform(-.2, .2), R.uniform(-.2, .2), 0), .75, i * .55, 0)
    for i in range(6): a = i * 1.05; b.tube([(0, 0, 0), (math.cos(a) * .22, math.sin(a) * .22, .55)], .012, 'yesil', 4); b.ico((math.cos(a) * .23, math.sin(a) * .23, .6), .075, 'cicek', 1, .1, sc=(1, 1, .7), smooth=True)
    b.out('kaynak_ot', ao=False)
    b = B()
    for i, (x, y, s) in enumerate([(0, 0, 1), (.28, .1, .65), (-.22, .2, .75), (.05, -.27, .5)]): b.lathe([(.07 * s, 0), (.05 * s, .3 * s), (.06 * s, .42 * s)], 'mantar_sap', (x, y, 0), 8); b.lathe([(.05 * s, .4 * s), (.26 * s, .4 * s), (.24 * s, .5 * s), (.12 * s, .6 * s), (.01, .63 * s)], 'mantar', (x, y, 0), 12)
    b.out('kaynak_mantar', ao=False)
    b = B(); 
    for i in range(5): kart(b, (R.uniform(-.25, .25), R.uniform(-.25, .25), 0), .8, i * .63, 0)
    for i in range(9): b.ico((R.uniform(-.35, .35), R.uniform(-.35, .35), R.uniform(.2, .6)), .085, 'meyve', 1, .05, smooth=True)
    b.out('kaynak_meyve', ao=False)
    b = B(); b.ico((0, 0, .2), .32, 'et', 2, .15, sc=(1.25, .85, .6), smooth=True); b.tube([(.25, 0, .22), (.62, .05, .3)], .05, 'kemik', 7); b.ico((.66, .05, .31), .085, 'kemik', 1, .1, smooth=True); b.box((0, 0, .03), (.95, .7, .05), 'hasir', bev=0); b.out('kaynak_et')
def kart(b, c, s, a, col):
    x, y, z = c; dx, dy = math.cos(a) * s / 4 * 1.6, math.sin(a) * s / 4 * 1.6; u0 = col * .25
    for k in (1, -1): b.quad([(x - dx, y - dy, z), (x + dx, y + dy, z), (x + dx, y + dy, z + s), (x - dx, y - dy, z + s)][::k], [(u0, 0), (u0 + .25, 0), (u0 + .25, 1), (u0, 1)][::k], 'yaprak')
def hurma():
    b = B(); H = 6.4; bend = .9
    b.tube([(bend * (t / 9) ** 2, .12 * math.sin(t), t / 9 * H) for t in range(10)], lambda t: .3 - .1 * t + (.12 if t < .05 else 0), 'govde', 9); top = Vector((bend, .05, H))
    b.ico(top + Vector((0, 0, .05)), .32, 'govde', 1, .2)
    def frond(a, el, L, w):
        n = 5; p = []; d = Vector((math.cos(a), math.sin(a), 0)); sd = Vector((-math.sin(a), math.cos(a), 0))
        for i in range(n + 1): t = i / n; p.append(top + d * L * t * math.cos(el * .5) + Vector((0, 0, L * (math.sin(el) * t - .95 * t * t))))
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            for s in (-1, 1):   # orta damardan iki yana sarkan yarımlar
                dr = Vector((0, 0, -.32 * w)); q = [p[i], p[i] + sd * s * w + dr, p[i + 1] + sd * s * w + dr, p[i + 1]]; uv = [(.875, t0), (.875 + s * .12, t0), (.875 + s * .12, t1), (.875, t1)]
                b.quad(q if s < 0 else q[::-1], uv if s < 0 else uv[::-1], 'yaprak', True)
    for i in range(9): frond(i / 9 * math.tau, .35, 3.1, .62)
    for i in range(7): frond(i / 7 * math.tau + .4, 1.0, 2.7, .55)
    for i in range(4):
        a = i * 1.6; c = top + Vector((math.cos(a) * .4, math.sin(a) * .4, -.35))
        for j in range(5): b.ico(c + Vector((R.uniform(-.14, .14), R.uniform(-.14, .14), -j * .1)), .09, 'meyve', 1, 0)
    b.out('hurma', aodist=1.4, tint=lambda p: 1.0)
bpy.ops.wm.read_factory_settings(use_empty=True)
JOBS = {'zigurat': zigurat, 'kapi': ruh_kapisi, 'lamassu': lamassu, 'evler': evler, 'nesneler': nesneler, 'hurma': hurma}
if __name__ == '__main__':
    for k in (sys.argv[1:] or JOBS): JOBS[k]()
