#!/usr/bin/env python3
# Edin — Ateş Ejderhası'ndan Su/Zehir/Taş Ejderhası, Başmu'dan Başmu Ana türetir: doku yeniden renklenir, gövde biçimi değişir,
# yüzgeç/diken/kaya/taç boynuz gibi özgün parçalar kemiğe bağlanır. İskelet aynıdır; rig haritaları ortaktır.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from creature_lib import *
ALT = (.93, .78, .48); TUN = (.80, .66, .52); LAC = (.12, .22, .55)
def renk(L, *k):   # koyudan açığa renk geçişi
    x = np.linspace(0, 1, len(k)); return np.stack([np.interp(L, x, [c[i] for c in k]) for i in range(3)], -1)
def boya(im, sicak, soguk, acik):
    a = im.astype(float) / 255; mx = a.max(-1); mn = a.min(-1); L = a @ [.3, .59, .11]; r = np.clip((a[..., 0] - np.maximum(a[..., 1], a[..., 2])) / np.maximum(mx, .02) * 1.9, 0, 1); horn = np.clip((L - .46) / .16, 0, 1) * np.clip(1.25 - (mx - mn) / np.maximum(mx, .02) * 2.2, 0, 1)
    c = renk(np.clip(L * 2.6, 0, 1), *sicak) * r[..., None] + renk(np.clip(L * 2.3, 0, 1), *soguk) * (1 - r[..., None]); return c * (1 - horn[..., None]) + renk(np.clip(L, 0, 1), *acik) * horn[..., None], L, r
def yap(id):
    kay = 'basmu' if id == 'basmu_ana' else 'ejder_ates'; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{MODELS}/{kay}/{kay}.glb')
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o.parent is None and not o.vertex_groups: bpy.data.objects.remove(o)
    ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]; arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; me = ob.data; MW = ob.matrix_world.copy(); BW = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}; B = lambda n: BW[n][0]
    mt = me.materials[0]; im = [n.image for n in mt.node_tree.nodes if n.type == 'TEX_IMAGE' and 'basecolor' in n.image.name][0]; W, H = im.size; px = np.array(im.pixels[:]).reshape(H, W, 4)[..., :3]; px = np.clip(px, 0, 1) * 255; emi = None
    Y = Yaratik.__new__(Yaratik); Y.hard = []; Y.bones = BW; Y.names = [g.name for g in ob.vertex_groups]
    bm = bmesh.new(); bm.from_mesh(me); bm.transform(MW); sis = {'ejder_su': -.004, 'ejder_zehir': -.006, 'ejder_tas': .011}.get(id, 0); bm.normal_update()
    ort = {}   # doku dikişinde aynı yerde birden çok köşe var: ortak normalle taşınmazsa gövdede yarık açılır
    for v in bm.verts: k = tuple(round(q, 5) for q in v.co); ort[k] = ort.get(k, V((0, 0, 0))) + v.normal
    for v in bm.verts: v.co += ort[tuple(round(q, 5) for q in v.co)].normalized() * sis
    tree = bvhtree.BVHTree.FromBMesh(bm)
    GERI = V((.83, .55, 0)).normalized(); YAN = V((-GERI.y, GERI.x, 0)); Q = (lambda x, y, z: GERI * x + YAN * y + V((0, 0, z))) if kay == 'ejder_ates' else (lambda x, y, z: V((x, y, z)))   # ejderha GLB'de çapraz durur: x geri, y yan
    def yuzey(p, d, uz=.4):   # p kemiğinden d yönündeki dış yüzey noktası
        p = V(p); d = V(d).normalized(); h = tree.ray_cast(p + d * uz, -d, uz); return (h[0], h[1]) if h[0] is not None and (h[0] - p).length < .13 else (p + d * .05, d)
    kuy = [f'tripo::Tail_{i}' for i in range(10)]
    def kuyruk_ust(i, t=0.):
        a = B(kuy[i]); b = B(kuy[min(9, i + 1)]) if i < 9 else B('bone_76'); p = a.lerp(b, t); d = (b - a).normalized(); u = V((0, 0, 1)); u = (u - d * u.dot(d)).normalized() if abs(d.z) < .9 else V((1, 0, 0)); h, n = yuzey(p, u); return h, u, d, kuy[i]
    SIRT = [('tripo::Head_2', Q(1, 0, .25)), ('tripo::Head_1', Q(1, 0, .1)), ('tripo::Head_0', Q(1, 0, .0))]; KAFA = B('tripo::Head_4') if kay == 'ejder_ates' else None
    if id == 'ejder_su':
        c, L, r = boya(px, [(.01, .05, .14), (.03, .22, .45), (.10, .52, .72), (.62, .92, .95)], [(.02, .05, .12), (.05, .18, .36), (.16, .42, .62), (.70, .92, .95)], [(.1, .2, .3), (.75, .9, .92), (1, 1, 1)])
        for i in range(0, 10):   # kuyruk boyunca yüzgeç
            for t in (0, .5): h, u, d, b = kuyruk_ust(i, t); s_ = .10 + .05 * math.sin((i + t) / 10 * math.pi); Y.tuy(h - u * .012, h + u * s_ + d * s_ * .8, .032, d.cross(u), b, (.04, .22, .42), (.35, .85, .95), None, .003)
        e = B('bone_77'); d = (e - B('tripo::Tail_9')).normalized(); s1 = Q(0, -1, 0)
        for i in range(7): a = (i - 3) * .32; q = (d * math.cos(a) + Q(1, 0, .1) * math.sin(a)).normalized(); Y.tuy(e - d * .03, e + q * .19, .036, s1, 'bone_77', (.04, .22, .42), (.40, .88, .98), None, .003)
        for s in (-1, 1):
            for i in range(5): a = .1 + i * .32; Y.tuy(KAFA + Q(*(.02, s * .035, 0)), KAFA + Q(*(.05 + .13 * math.cos(a), s * (.06 + .05 * math.sin(a)), .13 * math.sin(a) - .02)), .022, Q(0, s, .2), 'tripo::Head_4', (.04, .24, .46), (.45, .90, .98), None, .003)
        for n, u in SIRT: h, _ = yuzey(B(n), u); Y.tuy(h - V(u) * .02, h + V(u).normalized() * .10 + V((0, 0, .05)), .04, Q(0, 1, 0), n, (.04, .22, .42), (.35, .85, .95), None, .003)
        Y.halka((B('tripo::Head_0') + B('tripo::Head_1')) / 2, B('tripo::Head_1') - B('tripo::Head_0'), (.082, .075), .022, 'tripo::Head_0', 'altin', ALT, 20, .006); Y.halka(B('tripo::Head_1'), B('tripo::Head_1') - B('tripo::Head_0'), (.080, .072), .010, 'tripo::Head_0', 'tunc', LAC, 20, .006)
    elif id == 'ejder_zehir':
        c, L, r = boya(px, [(.02, .06, .01), (.12, .34, .04), (.42, .72, .10), (.85, 1, .4)], [(.02, .03, .03), (.07, .10, .09), (.18, .24, .18), (.6, .7, .5)], [(.15, .05, .2), (.55, .32, .62), (.95, .85, 1)])
        for i in range(10):
            for t in (0, .5): h, u, d, b = kuyruk_ust(i, t); l = .10 * (1 - i * .04); Y.tube([h - u * .01, h + u * l * .5 + d * l * .25, h + u * l + d * l * .8], [.013, .009, .001], 'boynuz', b, (.20, .06, .28), 6, True, (.78, .35, .95))
        for n, u in SIRT:
            for k in (-1, 0, 1): h, _ = yuzey(B(n), V(u) + Q(0, k * .5, 0)); w = (V(u) + Q(0, k * .5, 0)).normalized(); Y.tube([h - w * .01, h + w * .05, h + w * .09 + V((0, 0, .05))], [.012, .009, .001], 'boynuz', n, (.20, .06, .28), 6, True, (.78, .35, .95))
        for n, z in (('tripo::Head_0', .0), ('tripo::Head_1', -.02), ('tripo::Head_1', .03)):   # boyunda ışıyan zehir keseleri
            for s in (-1, 1): h, w = yuzey(B(n) + V((0, 0, z)), Q(-.55, s, .0)); Y.tube([h - w * .012, h + w * .004, h + w * .014, h + w * .019], [.024, .025, .016, .003], 'zehir', n, (1, 1, 1), 9)
        for s in (-1, 1): Y.boynuz(KAFA + Q(*(.03, s * .03, .03)), Q(.6, s * .4, .7), Q(.5, 0, 1), .17, .013, 'tripo::Head_4', (.25, .08, .32), (.80, .40, .95), .9, 7, 6)
    elif id == 'ejder_tas':
        c, L, r = boya(px, [(.10, .06, .03), (.46, .33, .20), (.76, .60, .40), (.96, .86, .66)], [(.06, .06, .06), (.24, .23, .22), (.46, .43, .38), (.80, .76, .66)], [(.3, .25, .2), (.8, .72, .58), (1, .95, .85)])
        N = fbm(np.stack(np.meshgrid(np.arange(W), np.arange(H)), -1).reshape(-1, 2) @ np.array([[1, 0, 0], [0, 1, 0]]) / 90., 1, 3).reshape(H, W); ms = np.clip((N - .22) * 5, 0, 1) * np.clip(L * 4, 0, 1); c = c * (1 - .6 * ms[..., None]) + np.array([.20, .28, .09]) * (.5 + L[..., None]) * .6 * ms[..., None]
        ck = np.clip(1 - np.abs(np.sin((N * 9 + noise(np.stack([np.zeros(W * H), *np.stack(np.meshgrid(np.arange(W), np.arange(H)), -1).reshape(-1, 2).T], 1) / 30.).reshape(H, W) * .6))) * 9, 0, 1) * np.clip(fbm(np.stack([np.ones(W * H) * 9, *np.stack(np.meshgrid(np.arange(W), np.arange(H)), -1).reshape(-1, 2).T], 1) / 200., 1, 2).reshape(H, W) * 3 + .1, 0, 1); emi = ck[..., None] * np.array([1, .52, .10]); R = random.Random(5)
        def kaya(p, d, r, b, col=(.66, .76, .84)):
            p = V(p); d = V(d).normalized(); t = d.cross(V((.3, 1, .2))).normalized(); w = d.cross(t); vs = []
            for hz, k, n in ((-.35, 1, 6), (.25, .92, 6), (.75, .5, 6)): vs += [tuple(p + d * hz * r + (t * math.cos(i / n * math.tau) + w * math.sin(i / n * math.tau)) * r * k * R.uniform(.78, 1.12)) for i in range(n)]
            vs.append(tuple(p + d * r * 1.0)); fs = [(j * 6 + i, j * 6 + (i + 1) % 6, j * 6 + 6 + (i + 1) % 6, j * 6 + 6 + i) for j in range(2) for i in range(6)] + [(12 + i, 12 + (i + 1) % 6, 18) for i in range(6)]; f = R.uniform(.75, 1.1); Y.add(vs, fs, 'kaya', b, tuple(x * f for x in col), False, 5)
        for i in range(9):
            for t in (0, .5): h, u, d, b = kuyruk_ust(i, t); kaya(h, u + d * .5, .040 - .0016 * i, b)
        e = B('bone_76'); [kaya(e + V((R.uniform(-.03, .03), R.uniform(-.03, .03), R.uniform(-.03, .03))), V((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-.6, 1))), .062, 'bone_76', (.58, .68, .77)) for _ in range(5)]
        for n, u in SIRT:
            for k in (-1, 0, 1): w = V(u) + Q(0, k * .7, 0); h, _ = yuzey(B(n), w); kaya(h, w, .042, n)
        for n in ('bone_13', 'bone_14', 'bone_30', 'bone_43', 'bone_12'): h, w = yuzey(B(n), Q(.4, .8 if (B(n) - B('tripo::Spine_2')).dot(YAN) > 0 else -.8, .7)); kaya(h, w, .05, n)
        for s in (-1, 1): Y.boynuz(KAFA + Q(*(.02, s * .035, .02)), Q(.7, s * .8, .4), Q(.2, s * .3, -1), .30, .022, 'tripo::Head_4', (.70, .60, .44), (.30, .25, .2), 3.6, 8, 11)
    else:   # Başmu Ana
        c = px / 255; L = c @ [.3, .59, .11]; mx = c.max(-1); sar = np.clip((c[..., 0] - c[..., 2]) / np.maximum(mx, .02) * 1.6 - .5, 0, 1); goz = np.clip((mx - .82) * 9, 0, 1) * np.clip((c[..., 0] - c[..., 2] - .55) * 5, 0, 1); k = renk(np.clip(L * 1.9, 0, 1), (.01, .03, .04), (.02, .14, .17), (.08, .36, .38), (.4, .75, .7)); y = renk(np.clip(L * 1.7, 0, 1), (.03, .04, .05), (.28, .17, .10), (.70, .46, .24), (.95, .8, .5)); c = k * (1 - sar[..., None]) + y * sar[..., None]; c = c * (1 - goz[..., None]) + np.array([1, .62, .08]) * goz[..., None]; emi = goz[..., None] * np.array([1, .5, .05]); R = random.Random(2)
        hd = B('tripo::Head_4'); bh = 'tripo::Head_4'
        for i, (dx, l, a) in enumerate(((.02, .17, .35), (-.02, .23, .62), (-.055, .19, .95))):   # taç: üç çift boynuz
            for s in (-1, 1): p = hd + V((dx, s * (.022 + i * .008), .035)); Y.boynuz(p, (-.25 - i * .25, s * a, 1), (.4, -s * .5, 1), l, .015, bh, (.24, .20, .17), (.72, .62, .46), .9, 8, 8); q = p + V((-.25 - i * .25, s * a, 1)).normalized() * l * .34; Y.halka(q, (-.2 - i * .2, s * a * .8, 1), .013, .012, bh, 'altin', ALT, 10, .004)
        T = [B(f'tripo::Tail_{i}') for i in range(1, 18)]
        for i in range(1, 16):
            d = (T[i + 1] - T[i - 1]).normalized(); p = T[i]; b = f'tripo::Tail_{i+1}'
            if i % 5 == 2: Y.halka(p, d, (.080 if i < 9 else .072, .078), .03, b, 'tunc', TUN, 18, .008); Y.halka(p, d, (.084 if i < 9 else .076, .082), .009, b, 'altin', ALT, 18, .008)
            else:
                h, n = yuzey(p, (R.uniform(-.4, .4), R.uniform(-.4, .4), 1)); w = .035 * R.uniform(.7, 1.2); u = V((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-.2, .5))).normalized(); t = n.cross(u).normalized(); u = t.cross(n); vs = [tuple(h + u * a * w + t * b_ * w * .6 + n * c_ * w * .5) for a in (-1, 1) for b_ in (-1, 1) for c_ in (-.4, 1)]; Y.add(vs, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (1, 5, 7, 3)], 'kerpic', b, (.78, .56, .38), False, 6)
        for i, n in enumerate(('bone_3', 'bone_4', 'bone_6')): Y.halka(B(n), BW[n][1] - B(n), (.066, .062), .016, n, 'altin', ALT, 18, .006)
    # doku yaz
    if id != 'basmu_ana': l_ = np.maximum(c @ [.3, .59, .11], 1e-3); c = c * (np.where(l_ > .34, .34 + .22 * (1 - np.exp(-(l_ - .34) / .22)), l_) / l_)[..., None]   # aşırı açık parçalar komşu koyu kenarlara beyaz nokta olarak taşmasın
    def yaz(ad, a, q=90): p = f'/tmp/edin_{id}_{ad}.jpg'; Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)[::-1]).save(p, quality=q); i = bpy.data.images.load(p); i.name = f'{id}_{ad}'; return i
    yeni = yaz('renk', c)
    for n in mt.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and n.image == im: n.image = yeni
        elif n.type == 'TEX_IMAGE': n.image.name = id + ('_normal' if 'normal' in n.image.name else '_rm')
    mt.name = 'govde_' + id
    if emi is not None: b = [n for n in mt.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]; t = mt.node_tree.nodes.new('ShaderNodeTexImage'); t.image = yaz('isik', emi); mt.node_tree.links.new(t.outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1
    uvl = bm.loops.layers.uv.active; [bm.loops.layers.float_color.remove(l) for l in list(bm.loops.layers.float_color)]; cl = bm.loops.layers.float_color.new('Color'); dl = bm.verts.layers.deform.active
    for f in bm.faces:
        for l in f.loops: l[cl] = (1, 1, 1, 1)
    mats = [None] + sorted({x[2] for x in Y.hard}); [me.materials.append(bpy.data.materials.new(m)) for m in mats[1:]]
    for vs, fs, mat, bone, col, sm, uk in Y.hard:
        q = [bm.verts.new(V(p)) for p in vs]; per = isinstance(col, list)
        for v in q: v[dl][ob.vertex_groups[bone].index] = 1
        for fi in fs:
            try: f = bm.faces.new([q[i] for i in fi])
            except ValueError: continue
            f.material_index = mats.index(mat); f.smooth = sm
            for l, i in zip(f.loops, fi): l[cl] = (*lin(col[i] if per else col), 1); l[uvl].uv = (vs[i][0] * uk * 2 + vs[i][1] * uk * 2, vs[i][2] * uk * 2)
    for m in me.materials[1:]: m.use_nodes = True; m.use_backface_culling = m.name != 'tuy'; b = m.node_tree.nodes['Principled BSDF']; a = m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'; m.node_tree.links.new(a.outputs[0], b.inputs['Base Color'])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3]); bm.transform(MW.inverted()); bm.normal_update(); bm.to_mesh(me); bm.free(); me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0
    for o in bpy.data.objects: o.select_set(True)
    out = f'{MODELS}/{id}'; os.makedirs(out, exist_ok=True); fp = f'{out}/{id}.glb'
    bpy.ops.export_scene.gltf(filepath=fp, export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False, export_skins=True, export_image_format='JPEG', export_jpeg_quality=88)
    print(id, 'üçgen', len(me.polygons), 'KB', os.path.getsize(fp) // 1024)
if __name__ == '__main__':
    yap(sys.argv[1])
    if '--onizle' in sys.argv: onizle(None, os.path.join(sys.argv[sys.argv.index('--onizle') + 1], sys.argv[1]), (35, 205) if sys.argv[1] == 'basmu_ana' else (-50, 120), 520, 520)
