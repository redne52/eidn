#!/usr/bin/env python3
# Edin — Bozkır ve Derin Edin haritalarını pişirir (bake_kiyi.py ile aynı çıktı biçimi). Bütün yerleşim layout dosyasındadır:
#   python3 godot/tools/art/bake_bolge.py bozkir|derin
# godot/data/<id>_layout.json → godot/data/<id>/{arazi.bin, props.json, bake.json}, godot/assets/<id>/{karisim,arazi_n,mini}.png
import os, sys, json, hashlib, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt, label
from scipy.spatial import cKDTree
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); ID = sys.argv[1]
LAY = f'{ROOT}/data/{ID}_layout.json'; L = json.load(open(LAY, encoding='utf-8')); T = L['terrain']; SEED = L['seed']
for d in ('data', 'assets'): os.makedirs(f'{ROOT}/{d}/{ID}', exist_ok=True)
SIZE = L['size'][0]; PAD = 60; CELL = .5; N = int((SIZE + 2 * PAD) / CELL); rs = np.random.default_rng(SEED); WATER = -.42
zz, xx = (np.mgrid[0:N, 0:N] + .5) * CELL - PAD; GP = np.stack([xx.ravel(), zz.ravel()], 1)
def noise(s, k): a = gaussian_filter(np.random.default_rng(SEED * 100 + k).standard_normal((N, N)), s / CELL, mode='wrap'); return a / a.std()
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def spline(pts):
    p = np.array(pts, float); q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = []
    for i in range(1, len(q) - 2):
        n = max(2, int(np.hypot(*(q[i + 1] - q[i])))); t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(.5 * (2 * q[i] + (q[i + 1] - q[i - 1]) * t + (2 * q[i - 1] - 5 * q[i] + 4 * q[i + 1] - q[i + 2]) * t**2 + (3 * q[i] - q[i - 1] - 3 * q[i + 1] + q[i + 2]) * t**3))
    return np.vstack(out + [p[-1:]])
def dist(pts): return cKDTree(pts).query(GP, workers=-1)[0].reshape(N, N)
def rad(p, r): return np.hypot(xx - p[0], zz - p[1]) - r
def at(f, x, z): return f[min(N - 1, max(0, int((z + PAD) / CELL))), min(N - 1, max(0, int((x + PAD) / CELL)))]
POI = {p['id']: p for p in L['pois']}; bekci = [m for m in L['minor'] if m['kind'] == 'bekci'][0]['pos']; mini_b = [m for m in L['minor'] if m['kind'] == 'miniboss'][0]['pos']; gec = [m for m in L['minor'] if m['kind'] == 'gecit'][0]['pos']
# ---------------- uzaklık alanları
wide = {'ana': 2.6, 'yan': 1.8, 'gizli': 1.1}; paths = [(p['kind'], spline(p['points'])) for p in L['paths']]; pd = np.full((N, N), 99.0)
for k, s in paths: pd = np.minimum(pd, dist(s) - wide[k])
E = T['edge']; wob = noise(9, 1) * 2.4 + noise(3, 2) * .8
gapx = E['gap'][0] if E.get('gap') else gec[0]
edge = np.maximum.reduce([E['west'] + wob - xx, E['north'] + wob - zz - 12 * smooth(13, 6, np.abs(xx - gec[0])), zz - (E['south'] + noise(12, 3) * 1.3), xx - (E['east'] - wob)])
ridge = np.full((N, N), -99.0); rh = np.zeros((N, N))
for i, r in enumerate(T['ridges']): d = r['width'] + noise(5, 10 + i) * 1.2 - dist(spline(r['points'])); m = d > ridge; ridge = np.where(m, d, ridge); rh = np.where(m, r['height'], rh)
ridge = np.minimum(ridge, np.minimum(pd - 1.2, rad(bekci, 19)))       # patikaları ve alanları kapatmaz
wd = np.full((N, N), 99.0); waters = []
for w in T['water']: s = spline(w['points']); waters.append((w, s)); wd = np.minimum(wd, dist(s) - w['width'] + noise(4, 6) * .5)
pond = np.full((N, N), 99.0)
for p in T['ponds']: pond = np.minimum(pond, rad(p['center'], p['radius']) + noise(4, 7) * .9)
pond = np.maximum(pond, 1.0 - pd)     # patika kıyıdan geçer
wet = np.minimum(wd, pond)
# ---------------- yükseklik
flat = np.min([rad(POI['kapi_avlusu']['pos'], 16), rad(POI['kamp']['pos'], 9), rad(bekci, 17), rad(mini_b, 11)] + [rad(p['pos'], 3) for p in L['props']], 0)
dune = noise(20, 21) * .6 + noise(7, 22) * .22 + .1 * noise(2.2, 23); dune = np.log1p(np.exp((dune + .3) * 2.2)) / 2.2
base = np.zeros((N, N))
for h in T['hills']: base = np.maximum(base, h['height'] * smooth(1.05, .3, np.hypot(xx - h['center'][0], zz - h['center'][1]) / h['radius'] + noise(8, 31) * .05))
H = base + dune * T['roll'] * (.2 + .8 * smooth(0, 9, flat)) * (.4 + .6 * smooth(0, 4, pd))
H += np.where(edge > 0, smooth(0, 5, edge) * (np.where(zz > E['south'] - 4, E['southHeight'], E['height']) + noise(10, 41) * 2.4) + np.minimum(10, np.maximum(0, edge - 5) * .24), 0)
H += np.where(ridge > 0, smooth(0, 3.6, ridge) * (rh + noise(6, 42) * 1.3), 0)
kiyi = smooth(3.2, -1.2, wet); H = H * (1 - kiyi) - 1.9 * kiyi * smooth(1.2, -2.2, wet) + .1 * kiyi
# ---------------- yerleşim ve engeller
props = []; block = np.zeros((N, N), bool)
def add(kind, x, z, yaw=0.0, s=1.0, r=0.0, **kw):
    props.append(dict(k=kind, x=round(float(x), 2), z=round(float(z), 2), yaw=round(float(yaw), 3), s=round(float(s), 3), **kw))
    if r > 0: block[np.hypot(xx - x, zz - z) < r] = True
def box(x, z, w, d, yaw=0.0): c, s = np.cos(yaw), np.sin(yaw); u = (xx - x) * c - (zz - z) * s; v = (xx - x) * s + (zz - z) * c; block[(np.abs(u) < w / 2) & (np.abs(v) < d / 2)] = True
def off(x, z, yaw, dx, dz): c, s = np.cos(yaw), np.sin(yaw); return x + dx * c + dz * s, z - dx * s + dz * c
gp = [m for m in L['landmarks'] if m['id'] == 'ruh_kapisi'][0]['pos']; add('ruh_kapisi', *gp, np.pi); box(gp[0] - 4.6, gp[1], 3.6, 3.4); box(gp[0] + 4.6, gp[1], 3.6, 3.4); block[(zz > gp[1] - .2) & (np.abs(xx - gp[0]) < 7)] = True
for p in L['props']:
    kw = {'tip': p['tip']} if 'tip' in p else {}; x, z = p['pos']; add(p['k'], x, z, p['yaw'], p['s'], p.get('r', 0), **kw)
    if 'box' in p: box(x, z, *p['box'], p['yaw'])
    if p['k'] == 'dikit_kemer': [block.__setitem__(np.hypot(xx - a, zz - b) < .85 * p['s'], True) for a, b in (off(x, z, p['yaw'], q * 1.7 * p['s'], 0) for q in (-1, 1))]
    if p['k'] == 'istar_kapisi': [box(x + q * 6.4, z, 5.6, 6) for q in (-1, 1)]
    if p['k'] == 'kaburga': [block.__setitem__(np.hypot(xx - a, zz - b) < .5, True) for a, b in (off(x, z, p['yaw'], q * 1.8 * p['s'], j * 1.15 * p['s']) for q in (-1, 1) for j in range(-3, 4))]
    if p['k'] == 'gecit': block[(zz < z + 1.5) & (np.abs(xx - x) < 9)] = True
    if p['k'] == 'son_kapi': block[(zz < z + 1.2) & (np.abs(xx - x) < 9.5)] = True
for k, s in paths:      # patika–su kesişimleri: köprü
    for w, c in waters:
        d, i = cKDTree(c).query(s); j = int(np.argmin(d))
        if d[j] < 1.2 and 1 < j < len(s) - 2:
            t = s[j + 1] - s[j - 1]; t = t / np.hypot(*t); n = max(1, int(np.ceil((w['width'] * 2 + 3) / 5.6)))
            for q in range(n): add('kopru', *(s[j] + t * (q - (n - 1) / 2) * 5.7), np.arctan2(t[0], t[1]), wide[k] / 2.6)
            u = (xx - s[j][0]) * t[0] + (zz - s[j][1]) * t[1]; v = -(xx - s[j][0]) * t[1] + (zz - s[j][1]) * t[0]; br = smooth(wide[k] - .1, wide[k] - .5, np.abs(v)) * (np.abs(u) < w['width'] + 4)
            H = H * (1 - br) + np.maximum(H, -.05) * br      # köprü altı toprak sırt: ayak tahtaya basar
cliff = (edge > .6) | (ridge > .6) | (xx < 2) | (zz < 2) | (zz > 238) | (xx > 238); deep = H < WATER - .55
def freef(): return np.minimum.reduce([distance_transform_edt(~(block | deep | cliff)) * CELL, np.where(pd < 0, 0, pd), np.where(flat < 0, 0, flat + .5), np.maximum(0, wet)])
free = freef()
for g in T['groves']:
    pts = []; c = 0
    for i in range(g['n'] * 40):
        if c >= g['n']: break
        a = rs.uniform(0, 6.283); q = g['radius'] * np.sqrt(rs.random()); x, z = g['center'][0] + np.cos(a) * q, g['center'][1] + np.sin(a) * q
        if at(free, x, z) < 1.7 or any((x - u) ** 2 + (z - v) ** 2 < g['gap'] ** 2 for u, v in pts): continue
        pts.append((x, z)); s = rs.uniform(.75, 1.3); add(g['kind'], x, z, rs.uniform(0, 6.28), s, .55 * s if g['kind'] != 'kristal_b' else .45 * s); c += 1
    free = freef()
def rocks(n, cond, a, b, solid=True):
    c = 0
    for i in range(n * 60):
        if c >= n: break
        x, z = rs.uniform(-8, 248, 2)
        if cond(x, z): s = rs.uniform(a, b); add('kaya_%s' % 'abc'[rs.integers(3)], x, z, rs.uniform(0, 6.28), s, s * .95 if solid and s > .5 else 0); c += 1
er = np.maximum(edge, ridge); nq = T['rocks']; far = lambda x, z: abs(x - gec[0]) > 10 or z > 30
rocks(nq['edge'], lambda x, z: -2.6 < at(er, x, z) < 1.2 and at(pd, x, z) > 3.4 and at(flat, x, z) > 1 and far(x, z), 1.4, 3.4)
rocks(nq['edge'], lambda x, z: 2 < at(er, x, z) < 14 and far(x, z), 2.4, 5.5, False); rocks(nq['big'], lambda x, z: 16 <= x < 224 and 16 <= z < 224 and at(free, x, z) > 2.4, .5, 1.5); rocks(nq['small'], lambda x, z: at(free, x, z) > .4, .12, .32, False)
free = freef()
for i in range(90):
    x, z = rs.uniform(14, 226, 2)
    if at(free, x, z) > 1.3 and ID == 'bozkir': add('cali', x, z, rs.uniform(0, 6.28), rs.uniform(.7, 1.5))
for p in L.get('taslar', []): add(p['k'], *p['pos'], p['yaw'], p['s'], p['r'])   # boğa sürülerinin dikili taşları (field.huy: hücum eden çarpınca sersemler); rastgele yerleşimi kaydırmaz
# ---------------- yüzey karışımı
patika = smooth(1.0, -.5, pd + noise(1.6, 51) * .5)
for p, r, a in ((POI['kapi_avlusu']['pos'], 13, .95), (POI['kamp']['pos'], 6, .8), (bekci, 15, .85), (mini_b, 9, .6)): patika = np.maximum(patika, smooth(1.5, -1.8, rad(p, r) + noise(2, 52)) * a)
green = np.maximum.reduce([smooth(8, 1, wet + noise(4, 61) * 1.5) * .95, smooth(-.3, 1.2, noise(13, 64)) * (.85 if ID == 'bozkir' else .95)]) * (1 - patika * .85)
gz, gx = np.gradient(H, CELL); slope = np.hypot(gx, gz); rock = np.clip(np.maximum(smooth(.6, 1.1, slope) * (H > .8), smooth(0, 3, er)), 0, 1)
bd = distance_transform_edt(~block) * CELL; ao = 1 - .5 * np.exp(-bd / 1.1); hb = gaussian_filter(H, 9); ao *= np.clip(1 - (hb - H) * .14, .6, 1.05)
A = f'{ROOT}/assets/{ID}'
Image.fromarray((np.clip(np.dstack([patika, green, rock, ao]), 0, 1) * 255).astype(np.uint8)).save(A + '/karisim.png', optimize=True)
gz, gx = np.gradient(H + noise(1.1, 71) * .012, CELL); v = np.dstack([-gx, -gz, np.ones((N, N))]); v /= np.linalg.norm(v, axis=2, keepdims=True); depth = np.clip((WATER - H) / 3, 0, 1)
Image.fromarray((np.dstack([v[..., 0] * .5 + .5, v[..., 1] * .5 + .5, depth]) * 255).astype(np.uint8)).save(A + '/arazi_n.png', optimize=True)
# ---------------- yürünebilirlik ve yükseklik ızgarası
deep = H < WATER - .55; solid = block | deep | cliff; sdf = np.clip(distance_transform_edt(~solid) - distance_transform_edt(solid) + np.where(solid, .5, -.5), -8, 8) * CELL
o0 = int(PAD / CELL); M = int(SIZE / CELL); step = 4; hgrid = gaussian_filter(H, .8)[::step, ::step].astype('<f4')
open(f'{ROOT}/data/{ID}/arazi.bin', 'wb').write(hgrid.tobytes() + (np.clip(sdf[o0:o0 + M, o0:o0 + M] / 4, -1, 1) * 127).round().astype(np.int8).tobytes())
# Kuraklık Çağı (rules.json → cag): derin su yürünür olur; yapı ve kayalıklar kalır
ks = block | cliff; ks = np.clip(distance_transform_edt(~ks) - distance_transform_edt(ks) + np.where(ks, .5, -.5), -8, 8) * CELL
open(f'{ROOT}/data/{ID}/kurak.bin', 'wb').write((np.clip(ks[o0:o0 + M, o0:o0 + M] / 4, -1, 1) * 127).round().astype(np.int8).tobytes())
def scatter(n, dens, a, b, seed):
    r = np.random.default_rng(seed); x = r.uniform(-10, 250, n); z = r.uniform(-10, 250, n); k = r.random(n) < dens[((z + PAD) / CELL).astype(int), ((x + PAD) / CELL).astype(int)]; tiles = {}
    for p, q, c, d in zip(x[k], z[k], r.uniform(0, 6.28, k.sum()), r.uniform(a, b, k.sum())): tiles.setdefault('%d_%d' % (p // 24, q // 24), []).extend([round(float(p), 2), round(float(q), 2), round(float(c), 2), round(float(d), 2)])
    return tiles
dry = (H > WATER + .12) & ~block & (rock < .4); G = T['grass']; gg = np.clip(green * 1.2 - .1, 0, 1) * dry * (pd > .2)
sc = {'cimen': scatter(80000, gg * .55 * G['cimen'], .55, 1.15, 1), 'kuru': scatter(90000, dry * (pd > .4) * (.08 + .42 * smooth(-.4, 1.2, noise(9, 81))) * (flat > 1) * G['kuru'], .6, 1.35, 2),
      'saz': scatter(70000, (wet > -1.6) * (wet < 2.2) * (H > WATER - .5) * (pd > 1.4) * ~block * .3 * G['saz'], .7, 1.25, 3)}
json.dump({'props': props, 'scatter': sc}, open(f'{ROOT}/data/{ID}/props.json', 'w'), separators=(',', ':'))
json.dump({'layout_sha256': hashlib.sha256(open(LAY, 'rb').read()).hexdigest(), 'pad': PAD, 'cell': CELL, 'grid': hgrid.shape[0], 'gridStep': step * CELL, 'walk': M, 'water': WATER, 'riverMid': [[round(float(a), 1), round(float(b), 1)] for a, b in waters[0][1][::12]]}, open(f'{ROOT}/data/{ID}/bake.json', 'w'))
# ---------------- mini harita
pal = {'bozkir': [(196, 168, 104), (138, 142, 74), (232, 206, 150), (112, 88, 70), (52, 104, 128), (32, 72, 98)], 'derin': [(58, 66, 104), (44, 118, 122), (128, 140, 186), (36, 34, 62), (24, 62, 110), (12, 30, 66)]}[ID]
C = np.ones((N, N, 3)) * np.array(pal[0], float) + (dune * 7)[..., None]
def mix(c, m): global C; C = C * (1 - m[..., None]) + np.array(c, float) * m[..., None]
mix(pal[1], np.clip(green, 0, 1) * .85); mix(pal[2], patika * .9); mix(pal[3], rock); mix(pal[4], smooth(WATER + .1, WATER - .3, H)); mix(pal[5], smooth(-1.2, -2.0, H)); C *= np.clip(1 + (-gx - gz) * .35, .6, 1.4)[..., None]
im = Image.fromarray(np.clip(C, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(im); Q = lambda x, z: ((x + PAD) / CELL, (z + PAD) / CELL)
ren = {'yurt': (3.4, (206, 176, 132)), 'kule': (4.2, (140, 116, 92)), 'mavi_duvar': (0, (52, 96, 190)), 'mavi_duvar_kirik': (0, (52, 96, 190)), 'akasya': (2.4, (92, 112, 52)), 'dev_mantar': (1.6, (90, 190, 210)), 'kiskanu': (6, (90, 220, 230)), 'yuva': (6.4, (120, 88, 56)), 'dikit_a': (1, (210, 200, 180)), 'dikit_b': (1, (210, 200, 180)), 'kristal_a': (1.2, (140, 170, 255))}
for p in props:
    if p['k'] in ('mavi_duvar', 'mavi_duvar_kirik'): d.rectangle([Q(p['x'] - 4.1, p['z'] - 1.2), Q(p['x'] + 4.1, p['z'] + 1.2)], fill=(52, 96, 190), outline=(20, 30, 70))
    elif p['k'] == 'istar_kapisi': [d.rectangle([Q(p['x'] + s * 6.4 - 2.8, p['z'] - 3), Q(p['x'] + s * 6.4 + 2.8, p['z'] + 3)], fill=(60, 110, 220), outline=(230, 190, 90), width=2) for s in (-1, 1)]
    elif p['k'] in ren: r, c = ren[p['k']]; d.ellipse([Q(p['x'] - r, p['z'] - r), Q(p['x'] + r, p['z'] + r)], fill=c, outline=tuple(int(q * .5) for q in c))
im.crop((o0, o0, o0 + M, o0 + M)).resize((512, 512), Image.LANCZOS).save(A + '/mini.png', optimize=True)
print(ID, 'props', len(props), {k: sum(1 for p in props if p['k'] == k) for k in sorted({p['k'] for p in props})}); print({k: sum(len(v) for v in t.values()) // 4 for k, t in sc.items()}, 'H', H.min(), H.max())
lab, _ = label(sdf > .55); start = at(lab, 120, 210); bad = []
for p in L['pois'] + [m for m in L['minor'] if m['kind'] != 'gecit'] + [q for q in L['props'] if q['k'] in ('sandik', 'tablet', 'tezgah', 'ors', 'kamp_atesi')]:
    x, z = p['pos']; i, j = int((z + PAD) / CELL), int((x + PAD) / CELL)
    if not (lab[i - 5:i + 6, j - 5:j + 6] == start).any(): bad.append(p.get('id') or p.get('tip') or p.get('type') or p.get('k'))
print('ulaşılamayan:', bad)
