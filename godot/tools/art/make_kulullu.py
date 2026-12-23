#!/usr/bin/env python3
# Edin — Yabani Kulullu: insan gövdeli, balık kuyruklu Mezopotamya yaratığı. Blender (bpy) ile özgün model + iskelet.
# Tripo modeli üretilince assets/models/kulullu_yabani/kulullu_yabani.glb üzerine konur (rig haritası da değişmeli).
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, bvhtree, noise
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'models', 'kulullu_yabani')); os.makedirs(OUT, exist_ok=True)
V = Vector; bpy.ops.wm.read_factory_settings(use_empty=True)
BONES = {  # ad: (baş, uç, ebeveyn)
 'kok': ((0, .1, .75), (0, .1, 1.0), None), 'bel': ((0, 0, .95), (0, -.08, 1.28), 'kok'), 'gogus': ((0, -.08, 1.28), (0, -.16, 1.86), 'bel'), 'boyun': ((0, -.16, 1.86), (0, -.26, 2.08), 'gogus'),
 'bas': ((0, -.26, 2.08), (0, -.4, 2.5), 'boyun'), 'cene': ((0, -.36, 2.1), (0, -.6, 1.95), 'bas'),
 'kolL_u': ((.5, -.1, 1.76), (.86, -.05, 1.38), 'gogus'), 'kolL_o': ((.86, -.05, 1.38), (.84, -.5, 1.2), 'kolL_u'), 'kolL_e': ((.84, -.5, 1.2), (.8, -.74, 1.14), 'kolL_o'),
 'kolR_u': ((-.5, -.1, 1.76), (-.86, -.05, 1.38), 'gogus'), 'kolR_o': ((-.86, -.05, 1.38), (-.84, -.5, 1.2), 'kolR_u'), 'kolR_e': ((-.84, -.5, 1.2), (-.8, -.74, 1.14), 'kolR_o'),
 'yuzL': ((.34, -.1, .45), (.66, -.3, .08), 'kok'), 'yuzR': ((-.34, -.1, .45), (-.66, -.3, .08), 'kok')}
TP = [(0, .1, .72), (0, .55, .52), (0, 1.0, .42), (0, 1.42, .36), (0, 1.82, .38), (0, 2.16, .52), (0, 2.42, .8)]
for i in range(6): BONES[f'kuyruk_{i}'] = (TP[i], TP[i + 1], f'kuyruk_{i-1}' if i else 'kok')
# ---------------------------------------------------------------- organik gövde: küreler/kapsüller → voksel birleşim
bm = bmesh.new()
def blob(c, r, sc=(1, 1, 1), rot=0):
    t = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r, matrix=Matrix.Translation(c) @ Matrix.Rotation(rot, 4, 'X') @ Matrix.Diagonal((*sc, 1)))
def limb(pts, rs, flat=1.0, n=14):
    pts = [V(p) for p in pts]
    for i in range(len(pts) - 1):
        for k in range(n):
            t = k / n; r = rs[i] + (rs[i + 1] - rs[i]) * t; blob(pts[i].lerp(pts[i + 1], t), r, (1, 1, flat))
    blob(pts[-1], rs[-1])
limb(TP, [.46, .47, .40, .31, .22, .14, .09], 1.0, 7); blob((0, -.12, .5), .42, (1, 1.05, .95)); blob((0, 0, .95), .38, (1.02, .92, 1))
blob((0, -.07, 1.25), .31, (1.08, .85, 1.1)); blob((0, -.1, 1.55), .40, (1.18, .82, .95)); blob((0, -.06, 1.74), .33, (1.5, .8, .7))
for s in (-1, 1):
    blob((s * .19, -.36, 1.62), .2, (1.1, .55, .8)); blob((s * .5, -.1, 1.77), .22)                      # göğüs, omuz
    limb([(s * .52, -.1, 1.74), (s * .7, -.07, 1.55), (s * .86, -.05, 1.38)], [.19, .17, .125], 1, 6); limb([(s * .86, -.05, 1.38), (s * .86, -.28, 1.27), (s * .84, -.5, 1.2)], [.13, .15, .085], 1, 6)
    blob((s * .83, -.6, 1.17), .12, (1, 1.1, .8))
    for f in range(3): limb([(s * (.76 + f * .07), -.66, 1.17), (s * (.75 + f * .08), -.78, 1.12)], [.05, .035], 1, 3)
    for r in range(3): blob((s * .11, -.335 + .0 * r, 1.36 - r * .13), .085, (1.1, .6, .8))                    # karın kasları
limb([(0, -.12, 1.85), (0, -.24, 2.08)], [.2, .19], 1, 5); blob((0, -.36, 2.24), .235, (.92, 1.02, 1.08)); blob((0, -.52, 2.17), .14, (1.1, 1, .8)); blob((0, -.48, 2.07), .13, (1.1, 1, .8))
for s in (-1, 1): blob((s * .1, -.55, 2.31), .07, (1.3, .6, .6)); blob((s * .15, -.45, 2.17), .09)
blob((0, -.63, 2.21), .055, (.9, 1, 1.4))
me = bpy.data.meshes.new('govde'); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new('govde', me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
me.remesh_voxel_size = .032; bpy.ops.object.voxel_remesh()
m = ob.modifiers.new('s', 'SMOOTH'); m.iterations = 5; m.factor = .5; bpy.ops.object.modifier_apply(modifier='s')
m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = 4200 / sum(len(p.vertices) - 2 for p in me.polygons); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
me = ob.data
# ---------------------------------------------------------------- tek mesh: gövde + yüzgeçler + tunç takılar
bm = bmesh.new(); bm.from_mesh(me); col = bm.loops.layers.float_color.new('Color'); uv = bm.loops.layers.uv.new('UVMap'); dl = bm.verts.layers.deform.new(); names = list(BONES); MATN = ['deri', 'tunc', 'goz']
def seg(p, a, b): a, b = V(a), V(b); d = b - a; t = max(0, min(1, (p - a).dot(d) / d.length_squared)); return (p - a - d * t).length
for v in bm.verts:
    ds = sorted(((seg(v.co, *BONES[n][:2]) * (1.35 if n[:3] in ('kol', 'yuz') and abs(v.co.x) < .42 else 1), n) for n in names if n != 'cene'))[:3]; ws = [1 / (d + .02) ** 5 for d, _ in ds]; s = sum(ws)
    for (d, n), w in zip(ds, ws):
        if w / s > .04: v[dl][names.index(n)] = w / s
def lerp(a, b, t): t = max(0, min(1, t)); return tuple(x + (y - x) * t for x, y in zip(a, b))
bm.normal_update()
for f in bm.faces:
    f.smooth = True; f.material_index = 0; n = f.normal; a = max(range(3), key=lambda i: abs(n[i]))
    for l in f.loops:
        p = l.vert.co; nn = l.vert.normal; k = 1.05; l[uv].uv = ((p.y, p.z) if a == 0 else ((p.x, p.z) if a == 1 else (p.x, p.y))); l[uv].uv *= k
        back = nn.y * .6 + nn.z * .55 if p.y < .3 else nn.z; ns = noise.noise(p * 3.1) * .5 + noise.noise(p * 9) * .25
        c = lerp((.40, .29, .13), (.035, .16, .14), back * 1.6 + .75 + ns * .5); c = lerp(c, (.008, .035, .055), back * 1.5 - .25 + ns)
        if abs(p.x) < .3 and p.y > .3 and nn.z > .5 and math.sin(p.y * 9) > .3: c = lerp(c, (.42, .09, .012), .5)
        if p.z > 1.9 and p.y < -.3: c = lerp(c, (.20, .22, .13), .45)
        l[col] = (*c, 1)
def add(vs, faces, mi, bone, color, smooth=False, uvs=None):
    q = [bm.verts.new(V(p)) for p in vs]
    for i, v in enumerate(q):
        b = bone(vs[i]) if callable(bone) else bone; v[dl][names.index(b)] = 1.0
    for fi in faces:
        try: f = bm.faces.new([q[i] for i in fi])
        except ValueError: continue
        f.material_index = mi; f.smooth = smooth
        for l, i in zip(f.loops, fi): l[col] = (*(color(i) if callable(color) else color), 1); l[uv].uv = (vs[i][0] * 1.5 + vs[i][1], vs[i][2] * 1.5)
def tube(pts, rs, mi, bone, color, n=7, smooth=True):
    pts = [V(p) for p in pts]; vs = []; fs = []; side = None
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized(); side = (d.cross(V((0, 0, 1)) if abs(d.z) < .9 else V((1, 0, 0))) if side is None else side - d * side.dot(d)).normalized(); w = d.cross(side)
        r = rs[i] if isinstance(rs, (list, tuple)) else rs; vs += [tuple(p + side * math.cos(a / n * math.tau) * r + w * math.sin(a / n * math.tau) * r) for a in range(n)]
    for i in range(len(pts) - 1): fs += [(i * n + a, (i + 1) * n + a, (i + 1) * n + (a + 1) % n, i * n + (a + 1) % n) for a in range(n)]
    fs += [tuple(range(n)), tuple(range((len(pts) - 1) * n, len(pts) * n))[::-1]]; add(vs, fs, mi, bone, color, smooth)
def fan(base, tips, bone, c0=(.015, .07, .08), c1=(.55, .11, .012)):    # iki yüzlü yüzgeç: kaburgalı yelpaze
    n = len(tips); vs = []; fs = []
    for i in range(n):
        b, t = V(base[i]), V(tips[i]); vs += [tuple(b), tuple(b.lerp(t, .55)), tuple(t)]
        if i < n - 1: nb, nt = V(base[i + 1]), V(tips[i + 1]); mb = (b + nb) / 2; mt = (t + nt) / 2; vs += [tuple(mb), tuple(mb.lerp(mt, .5)), tuple(mb.lerp(mt, .82))]
    k = 3
    for i in range((n - 1) * 2):
        o = i * k; fs += [(o, o + 3, o + 4, o + 1), (o + 1, o + 4, o + 5, o + 2)]
    cf = lambda i: c0 if i % 3 == 0 else (lerp(c0, c1, .55) if i % 3 == 1 else c1)
    add(vs, fs, 0, bone, cf); add([(x + .004, y + .004, z) for x, y, z in vs], [f[::-1] for f in fs], 0, bone, cf)
fan([(0, 2.36, .74)] * 7, [(math.sin(a) * .10, 2.4 + math.cos(a) * .85 * (1 - .25 * math.cos(a * 2)), .8 + math.sin(a) * .95) for a in [(-1.15 + i * 2.3 / 6) + .35 for i in range(7)]], 'kuyruk_5')
for s in (-1, 1): fan([(s * .02, 2.3, .72)] * 5, [(s * (.25 + .5 * math.sin(a)), 2.35 + math.cos(a) * .8, .74 + .1 * math.sin(a)) for a in [i * .35 for i in range(5)]], 'kuyruk_5')
D = [(-.02, 1.95), (.24, 1.8), (.27, 1.55), (.22, 1.3), (.3, 1.08), (.5, .95), (.8, .82), (1.1, .74)]; H = [.12, .42, .52, .42, .38, .42, .32, .1]
fan([(0, y, z) for y, z in D], [(0, y + h * .75, z + h * .8) for (y, z), h in zip(D, H)], lambda p: 'gogus' if p[2] > 1.45 and p[1] < .75 else ('bel' if p[2] > 1.15 and p[1] < .75 else ('kok' if p[1] < .6 else 'kuyruk_1')))
for s, q in ((1, 'L'), (-1, 'R')):
    fan([(s * .93, y, z) for y, z in ((-.05, 1.42), (-.18, 1.36), (-.3, 1.3), (-.42, 1.25))], [(s * 1.18, .22, 1.62), (s * 1.24, .06, 1.42), (s * 1.18, -.12, 1.26), (s * 1.02, -.35, 1.2)], f'kol{q}_o')
    fan([(s * .2, -.3, 2.3), (s * .215, -.3, 2.22), (s * .2, -.3, 2.14)], [(s * .52, .02, 2.5), (s * .58, 0, 2.25), (s * .42, -.05, 2.02)], 'bas')
    fan([(s * .36, -.02, .5), (s * .38, -.16, .42), (s * .36, -.3, .36)], [(s * .85, .28, .05), (s * 1.02, -.12, .04), (s * .8, -.52, .04)], f'yuz{q}'); tube([(s * .3, -.12, .5), (s * .62, -.14, .2), (s * .8, -.14, .06)], [.15, .09, .03], 0, f'yuz{q}', (.02, .09, .09))
    for f in range(3): tube([(s * (.75 + f * .08), -.77, 1.125), (s * (.75 + f * .085), -.88, 1.08), (s * (.75 + f * .085), -.94, 1.0)], [.028, .02, .003], 1, f'kol{q}_e', (.12, .10, .07), 5)
    tube([(s * .87, -.12, 1.345), (s * .865, -.22, 1.3)], .165, 1, f'kol{q}_o', (.9, .72, .42), 12); tube([(s * .6, -.09, 1.67), (s * .66, -.08, 1.6)], .19, 1, f'kol{q}_u', (.9, .72, .42), 12)
    tube([(s * .12, -.34, 2.47), (s * .3, -.36, 2.5), (s * .38, -.38, 2.62), (s * .34, -.42, 2.76)], [.055, .05, .036, .004], 1, 'bas', (1.2, 1.0, .62)); tube([(s * .12, -.33, 2.56), (s * .24, -.34, 2.6), (s * .28, -.36, 2.7), (s * .25, -.4, 2.8)], [.042, .038, .026, .003], 1, 'bas', (1.2, 1.0, .62))
    e = V((s * .105, -.6, 2.285)); tube([e + V((0, .03, 0)), e, e + V((0, -.018, 0))], [.05, .05, .02], 2, 'bas', (1, 1, 1), 8)
for (y0, z0, r0), (y1, z1, r1) in zip([(-.33, 2.38, .25), (-.33, 2.44, .245), (-.32, 2.6, .2), (-.31, 2.72, .13)], [(-.33, 2.44, .245), (-.32, 2.6, .2), (-.31, 2.72, .13), (-.31, 2.78, .03)]): tube([(0, y0, z0), (0, y1, z1)], [r0, r1], 1, 'bas', (.8, .62, .36), 14)
R = random.Random(3)
for i in range(9):          # sakal: burulmuş dokunaçlar
    x = (i - 4) * .042; L = .52 - abs(i - 4) * .045; y = -.6 + abs(i - 4) * .035
    tube([(x, y, 2.08), (x * 1.25, y - .05, 2.0), (x * 1.35 + R.uniform(-.02, .02), y - .02, 2.02 - L * .6), (x * 1.2, y - .07, 2.02 - L)], [.036, .038, .028, .006], 0, 'cene', (.012, .045, .05) if i % 2 else (.022, .08, .08), 5)
tube([(0, -.02, .96), (0, -.03, 1.06)], [.43, .41], 1, 'bel', (.95, .74, .4), 20)
for i in range(11): a = -1.25 + i * .25; tube([(math.sin(a) * .42, -.02 - math.cos(a) * .4, .98), (math.sin(a) * .47, -.02 - math.cos(a) * .47, .8), (math.sin(a) * .46, -.02 - math.cos(a) * .46, .66)], [.07, .062, .02], 1, 'kok', (.8, .6, .34) if i % 2 else (.25, .42, .75), 6, False)
# üç dişli mızrak (sağ el)
H0 = V((-.8, -.66, 1.17)); dr = V((.05, -.42, .9)).normalized(); tube([H0 - dr * 1.05, H0 + dr * 1.0], .028, 1, 'kolR_e', (.34, .22, .14), 7); T = H0 + dr * 1.0; sd = dr.cross(V((1, 0, 0))).normalized()
tube([T - dr * .06, T + dr * .06], .05, 1, 'kolR_e', (1, .8, .45), 8); tube([T + dr * .02, T + dr * .3, T + dr * .52], [.03, .036, .002], 1, 'kolR_e', (1, .8, .45), 6)
for s in (-1, 1): X = V((1, 0, 0)) * s; tube([T, T + X * .14 + dr * .04, T + X * .17 + dr * .2, T + X * .15 + dr * .44], [.026, .026, .03, .002], 1, 'kolR_e', (1, .8, .45), 6)
bm.normal_update()
# ortam gölgesi
tree = bvhtree.BVHTree.FromBMesh(bm); rnd = random.Random(1); dirs = [V((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized() for _ in range(36)]; cache = {}
for f in bm.faces:
    for l in f.loops:
        i = l.vert.index; key = l.vert
        if key not in cache:
            nn = l.vert.normal; p = l.vert.co + nn * .025; t = h = 0
            for d in dirs:
                w = d.dot(nn)
                if w <= .05: continue
                t += w; r = tree.ray_cast(p, d, .9)
                if r[0] is not None: h += w * (1 - r[3] / .9 * .7)
            cache[key] = max(.4, 1 - h / max(t, .01) * .8)
        k = cache[key] if f.material_index != 2 else 1; c = l[col]; l[col] = (c[0] * k, c[1] * k, c[2] * k, 1)
me = bpy.data.meshes.new('kulullu'); bm.to_mesh(me); bm.free()
for n in MATN: me.materials.append(bpy.data.materials.new(n))
o2 = bpy.data.objects.new('kulullu', me); bpy.context.collection.objects.link(o2); bpy.data.objects.remove(ob)
for n in names: o2.vertex_groups.new(name=n)
arm = bpy.data.armatures.new('iskelet'); ao = bpy.data.objects.new('iskelet', arm); bpy.context.collection.objects.link(ao); bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
for n, (h, t, p) in BONES.items():
    e = arm.edit_bones.new(n); e.head = h; e.tail = t
    if p: e.parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT'); o2.parent = ao; mo = o2.modifiers.new('a', 'ARMATURE'); mo.object = ao
me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=f'{OUT}/kulullu_yabani.glb', export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_skins=True)
print('üçgen', sum(len(p.vertices) - 2 for p in me.polygons), os.path.getsize(f'{OUT}/kulullu_yabani.glb') // 1024, 'KB')
