#!/usr/bin/env python3
# Edin — Kıyı haritasını pişirir: godot/data/kiyi_layout.json → arazi yüksekliği, yüzey karışımı, yürünebilirlik
# (engellere uzaklık), yerleşim listesi ve mini harita. Oyun bu çıktıları okur; harita değişince yeniden çalıştır:
#   python3 godot/tools/art/bake_kiyi.py        (numpy, scipy, pillow gerekir)
# Çıktılar: godot/data/kiyi/{arazi.bin, props.json, bake.json}, godot/assets/kiyi/{karisim,arazi_n,mini}.png
import os, json, hashlib, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates
from scipy.spatial import cKDTree
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
LAY = os.path.join(ROOT, 'data', 'kiyi_layout.json')
L = json.load(open(LAY, encoding='utf-8'))
os.makedirs(ROOT + '/data/kiyi', exist_ok=True); os.makedirs(ROOT + '/assets/kiyi', exist_ok=True)
SIZE = L['size'][0]; PAD = 60; CELL = .5
N = int((SIZE + 2 * PAD) / CELL)                 # 720
rs = np.random.default_rng(11)
zz, xx = (np.mgrid[0:N, 0:N] + .5) * CELL - PAD   # bölge koordinatları (metre)

def noise(s, seed):
    a = gaussian_filter(np.random.default_rng(seed).standard_normal((N, N)), s / CELL, mode='wrap'); return a / a.std()
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def spline(pts, step=1.0):
    p = np.array(pts, float)
    if len(p) == 2: n = int(np.hypot(*(p[1] - p[0])) / step) + 1; return p[0] + (p[1] - p[0]) * np.linspace(0, 1, n)[:, None]
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = []
    for i in range(1, len(q) - 2):
        n = max(2, int(np.hypot(*(q[i + 1] - q[i])) / step)); t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(.5 * (2 * q[i] + (q[i + 1] - q[i - 1]) * t + (2 * q[i - 1] - 5 * q[i] + 4 * q[i + 1] - q[i + 2]) * t**2 + (3 * q[i] - q[i - 1] - 3 * q[i + 1] + q[i + 2]) * t**3))
    return np.vstack(out + [p[-1:]])
GP = np.stack([xx.ravel(), zz.ravel()], 1)
def dist(pts): return cKDTree(pts).query(GP, workers=-1)[0].reshape(N, N)
def poly(pts):
    im = Image.new('L', (N, N)); ImageDraw.Draw(im).polygon([((x + PAD) / CELL, (z + PAD) / CELL) for x, z in pts], fill=1); return np.asarray(im) > 0
POI = {p['id']: p for p in L['pois']}; MARK = {m['id']: m for m in L['landmarks']}; T = L['terrain']

# ---------------- uzaklık alanları
river = spline([(p[0], p[1]) for p in ([[T['river']['points'][0][0] + 10, -70]] + T['river']['points'] + [[236, 310]])])
dr = dist(river)
canals = [spline(c) for c in T['canals']]; dc = np.min([dist(c) for c in canals], 0)
wide = {'ana': 2.6, 'yan': 1.7, 'gizli': 1.0}
paths = [(p['kind'], spline(p['points'])) for p in L['paths']]
pd = np.full((N, N), 99.0)   # patika kenarına uzaklık (<0: içinde)
for k, s in paths: pd = np.minimum(pd, dist(s) - wide[k])
def rad(p, r): return np.hypot(xx - p[0], zz - p[1]) - r
cave = POI['nehir_magarasi']['pos']
spit = dist(spline([(186, 132), (194, 126), (199, 118), (204, 110), (208, 102), (211, 95)])) + noise(5, 5) * .8     # mağara burnu
wob = noise(9, 1) * 2.6 + noise(3, 2) * .8
west = T['ridge']['west'] + wob - xx; north = T['ridge']['north'] + wob - zz; south = zz - (T['ridge']['south'] + noise(12, 3) * 1.5)
# kuzeydoğuda Bozkır geçidi: kayalıkta boğaz
gec = [m for m in L['minor'] if m['kind'] == 'gecit'][0]['pos']; gap = smooth(9, 4, np.hypot(xx - gec[0] + 14, np.maximum(0, zz - gec[1]) * 0))
north = north - gap * smooth(-40, 10, zz + 40) * 14

# ---------------- yükseklik
flat = np.min([rad(POI['kapi_avlusu']['pos'], 15), rad(POI['kamp']['pos'], 8), rad(POI['lahmu_alani']['pos'], 16), rad(POI['zigurat_etegi']['pos'], 11),
    rad(POI['sazlik_koyu']['pos'], 12), rad(MARK['zigurat']['pos'], 31)], 0)
dune = noise(22, 21) * .55 + noise(7, 22) * .22 + .12 * noise(2.2, 23)
dune = np.log1p(np.exp((dune + .25) * 2.2)) / 2.2      # çukurlar su seviyesinin altına inmesin
H = dune * (.25 + .75 * smooth(0, 8, flat)) * (.35 + .65 * smooth(0, 4, pd))
for h in T['hills']:
    d = np.hypot((xx - h['center'][0]) * 1.0, zz - h['center'][1]) / h['radius'] + noise(8, 31) * .05
    H = H + h['height'] * smooth(1.05, .28, d)
H += np.where(west > 0, smooth(0, 5, west) * (9 + noise(10, 41) * 2.5) + np.minimum(9, np.maximum(0, west - 5) * .22), 0)
H += np.where(north > 0, smooth(0, 5, north) * (11 + noise(10, 42) * 2.5) + np.minimum(10, np.maximum(0, north - 5) * .25), 0) * (1 - smooth(40, 20, np.abs(xx - 108)) * .35)
H += np.where(south > 0, smooth(0, 14, south) * (4.5 + noise(14, 43) * 1.2), 0) * smooth(6, 16, np.abs(xx - 120))
bank = smooth(17, 11.5, dr + noise(4, 6) * .7)
land = spit < 7.5
rb = np.where(land, bank * smooth(3.6, 7.6, spit), bank)
H = H * (1 - bank) + bank * (-2.9 + .0) * 1.0 * rb / np.maximum(bank, 1e-6) + np.where(land, bank * (1 - rb / np.maximum(bank, 1e-6)) * .25, 0)
H += smooth(16, 26, xx - np.interp(zz, river[:, 1], river[:, 0])) * (1.6 + noise(9, 8) * .8)        # doğu kıyısı
can = smooth(3.1, 1.3, dc) * smooth(-.2, 2.2, pd) * (dr > 14)     # patika altında toprak köprü
H = H * (1 - can) - 1.05 * can + .22 * smooth(5.2, 3.6, dc) * smooth(2.4, 3.4, dc) * smooth(0, 2, pd) * (dr > 16)
WATER = -.42

# ---------------- yerleşim (props) ve engeller
props = []; block = np.zeros((N, N), bool)
def add(kind, x, z, yaw=0.0, s=1.0, r=0.0, **kw):
    props.append(dict(k=kind, x=round(float(x), 2), z=round(float(z), 2), yaw=round(float(yaw), 3), s=round(float(s), 3), **kw))
    if r > 0: block[np.hypot(xx - x, zz - z) < r] = True
def box(x, z, w, d, yaw=0.0):
    c, s = np.cos(yaw), np.sin(yaw); u = (xx - x) * c - (zz - z) * s; v = (xx - x) * s + (zz - z) * c; block[(np.abs(u) < w / 2) & (np.abs(v) < d / 2)] = True
zp = MARK['zigurat']['pos']; add('zigurat', *zp); box(*zp, 47, 47); box(zp[0], zp[1] + 27, 9, 9)
lm = MARK['lamassu']['pos']; add('lamassu', *lm, yaw=.7); box(*lm, 6, 9.5, .7); add('kirik_kanat', lm[0] + 7.5, lm[1] + 3.5, .4, r=1.6)
gp = MARK['ruh_kapisi']['pos']; add('ruh_kapisi', *gp); box(gp[0] - 4.6, gp[1], 3.6, 3.4); box(gp[0] + 4.6, gp[1], 3.6, 3.4); block[(zz > gp[1] - .2) & (np.abs(xx - gp[0]) < 7)] = True
vx, vz = POI['sazlik_koyu']['pos']
for k, x, z, yw, w, d in [('harabe_a', 152, 180, .15, 8, 7), ('harabe_b', 166.5, 190, -.25, 9, 7.5), ('harabe_c', 182.5, 188, .5, 8, 7)]: add(k, x, z, yw); box(x, z, w, d, yw)
for x, z, yw in [(101, 204, 0), (139, 204, 0), (101, 218, 0), (139, 218, 0)]: add('ev', x, z, yw + (np.pi / 2 if x < 120 else -np.pi / 2)); box(x, z, 7.4, 7.4)
cx, cz = POI['kapi_avlusu']['pos']
add('ors', 129.5, 210.5, -.9, r=1.5); add('tezgah', 110.5, 210.5, .9, r=1.7)
for sx in (-1, 1):
    for z in (199.5, 222.5): add('sutun', cx + sx * 9.5, z, 0, r=.8)
kp = POI['kamp']['pos']; add('kamp_atesi', *kp, r=1.05)
for a in (.5, 2.5, 4.4): add('kutuk', kp[0] + np.cos(a) * 3.1, kp[1] + np.sin(a) * 3.1, -a, r=.6)
add('cadir', kp[0] - 6.4, kp[1] - 4.4, .9, r=2.1)
la = POI['lahmu_alani']['pos']
for i in range(8):
    a = i / 8 * 2 * np.pi + .2; add('sancak' if i % 2 else 'sutun_kirik', la[0] + np.cos(a) * 15.2, la[1] + np.sin(a) * 15.2, -a, r=.7)
ze = POI['zigurat_etegi']['pos']
for a, k in [(.4, 'sutun_kirik'), (1.7, 'sutun'), (2.9, 'sutun_kirik'), (5.6, 'sutun')]: add(k, ze[0] + np.cos(a) * 10.5, ze[1] + np.sin(a) * 10.5, a, r=.8)
for m in L['minor']:
    x, z = m['pos']
    if m['kind'] == 'sandik': add('sandik', x, z, .6, r=.7, tip=m['type'])
    elif m['kind'] == 'sunak': add('sunak', x, z, .3, r=1.2)
    elif m['kind'] == 'gecit': add('gecit', x - 14, z, 0); block[(zz < z + 1.5) & (np.abs(xx - x + 14) < 9)] = True
for tid, (ox, oz) in {'lamassu_tepesi': (4, 3), 'nehir_magarasi': (1.5, -4), 'sazlik_koyu': (4, -4), 'zigurat_etegi': (7, 4), 'lahmu_alani': (-9, 6)}.items():
    p = POI[tid]['pos']; add('tablet', p[0] + ox, p[1] + oz, .5, r=.45, tip=tid)
add('magara', cave[0] + 7.5, cave[1] - 16.0, -.35); box(cave[0] + 7.5, cave[1] - 16.5, 7, 5, -.35)
# köprüler: patika-kanal kesişimleri
for k, s in paths:
    for c in canals:
        d, i = cKDTree(c).query(s); j = int(np.argmin(d))
        if d[j] < 1.0 and 1 < j < len(s) - 2:
            t = s[j + 1] - s[j - 1]; add('kopru', *s[j], np.arctan2(t[0], t[1]), wide[k] / 2.6)
clear = lambda x, z: map_coordinates(free, [[(z + PAD) / CELL], [(x + PAD) / CELL]], order=1)[0]
deep = (H < WATER - .75) & (dr < 16); cliff = (west > .6) | (north > .6) | (south > 2) | (xx < 2) | (zz < 2) | (zz > 238) | (xx > np.interp(zz, river[:, 1], river[:, 0]) + 5)
free = np.minimum.reduce([distance_transform_edt(~(block | deep | cliff)) * CELL, np.where(pd < 0, 0, pd), np.where(dc < 4, 0, dc - 3), smooth(0, 1, flat) * 50])
def inside(x, z, m=0): return m <= x < SIZE - m and m <= z < SIZE - m
def at(f, x, z): return f[min(N - 1, max(0, int((z + PAD) / CELL))), min(N - 1, max(0, int((x + PAD) / CELL)))]
# hurmalık + kanal boyu palmiyeler + kıyı
o = T['orchard']; palms = []
def palm(x, z, s=None):
    if any((x - a) ** 2 + (z - b) ** 2 < 10 for a, b in palms) or at(free, x, z) < 1.1: return False
    palms.append((x, z)); add('hurma', x, z, rs.uniform(0, 6.28), s or rs.uniform(.85, 1.25), r=.42); return True
for i in range(260):
    a = rs.uniform(0, 6.28); r = o['radius'] * np.sqrt(rs.random())
    if len(palms) < 26: palm(o['center'][0] + np.cos(a) * r, o['center'][1] + np.sin(a) * r)
for c in canals:
    for p in c[::7]:
        if rs.random() < .55: a = rs.uniform(0, 6.28); palm(p[0] + np.cos(a) * 5.5, p[1] + np.sin(a) * 5.5)
for i in range(700):
    x, z = rs.uniform(150, 215), rs.uniform(5, 235); d = at(dr, x, z)
    if 17 < d < 30 and rs.random() < .12: palm(x, z)
for x, z in [(106, 198), (134, 198), (108, 224), (132, 224), (126, 121), (112, 134)]: palm(x, z, 1.1)
for i in range(40):   # karşı kıyı (ulaşılmaz, manzara)
    z = rs.uniform(-20, 260); x = np.interp(z, river[:, 1], river[:, 0]) + rs.uniform(19, 42); add('hurma', x, z, rs.uniform(0, 6.28), rs.uniform(.9, 1.4))
# kayalar
def rocks(n, cond, smin, smax, solid=True):
    c = 0
    for i in range(n * 60):
        if c >= n: break
        x, z = rs.uniform(-8, 248, 2)
        if not cond(x, z): continue
        s = rs.uniform(smin, smax); add('kaya_%s' % 'abc'[rs.integers(3)], x, z, rs.uniform(0, 6.28), s, r=s * .95 if solid and s > .5 else 0); c += 1
near = lambda f, a, b: (lambda x, z: a < at(f, x, z) < b)
rocks(46, lambda x, z: -3 < at(np.maximum(west, north), x, z) < 1.2 and at(free, x, z) > -1 and abs(x - 200) > 11, 1.5, 3.6)
rocks(60, lambda x, z: 2 < at(np.maximum(west, north), x, z) < 14, 2.5, 6, False)
rocks(38, lambda x, z: inside(x, z, 16) and at(free, x, z) > 2.5, .5, 1.5)
rocks(90, lambda x, z: inside(x, z, 6) and at(free, x, z) > .4, .12, .32, False)
rocks(26, lambda x, z: 11.5 < at(dr, x, z) < 14.5 and at(spit, x, z) > 5, .5, 1.3)
free = np.minimum(free, distance_transform_edt(~block) * CELL)
for i in range(70):
    x, z = rs.uniform(14, 210), rs.uniform(14, 230)
    if at(free, x, z) > 1.5: add('cali', x, z, rs.uniform(0, 6.28), rs.uniform(.7, 1.4))
for i in range(26):
    x, z = rs.uniform(90, 185), rs.uniform(170, 226)
    if at(free, x, z) > .7: add('kup', x, z, rs.uniform(0, 6.28), rs.uniform(.7, 1.15), r=.3)

# ---------------- yüzey karışımı: R patika, G bitki/nem, B kaya, A çevresel gölge
patika = smooth(1.0, -.5, pd + noise(1.6, 51) * .45)
patika = np.maximum(patika, smooth(1.5, -1.5, rad(POI['kapi_avlusu']['pos'], 13) + noise(2, 52)) * .95)
patika = np.maximum(patika, smooth(1.5, -2, rad(kp, 5.5) + noise(2, 53)) * .8); patika = np.maximum(patika, smooth(2, -2, rad(la, 14.5) + noise(2, 54)) * .85)
reed = np.max([poly(p) for p in T['reeds']], 0).astype(float); reed = gaussian_filter(reed, 5) * smooth(12, 19, rad(la, 0))
green = np.maximum.reduce([smooth(9, 3, dc + noise(4, 61) * 1.6) * .95 * (dr > 14), reed * smooth(32, 20, dr), smooth(5, -4, rad(o['center'], o['radius'] + 2) + noise(4, 62) * 1.5) * .9,
    smooth(23, 16, dr + noise(4, 63) * 1.5) * .8, smooth(.6, 1.7, noise(11, 64)) * .45]) * (1 - patika * .85)
gz, gx = np.gradient(H, CELL); slope = np.hypot(gx, gz)
rock = np.clip(np.maximum(smooth(.55, 1.05, slope) * ((west > -2) | (north > -2) | (H > 1.5)), smooth(0, 4, np.maximum(west, north))), 0, 1)
bd = distance_transform_edt(~block) * CELL; ao = 1 - .5 * np.exp(-bd / 1.1); hb = gaussian_filter(H, 9); ao *= np.clip(1 - (hb - H) * .16, .6, 1.05)
Image.fromarray((np.clip(np.dstack([patika, green, rock, ao]), 0, 1) * 255).astype(np.uint8)).save(ROOT + '/assets/kiyi/karisim.png', optimize=True)
hf = H + noise(1.1, 71) * .012; gz, gx = np.gradient(hf, CELL); v = np.dstack([-gx, -gz, np.ones((N, N))]); v /= np.linalg.norm(v, axis=2, keepdims=True)
depth = np.clip((WATER - H) / 3, 0, 1)
Image.fromarray((np.dstack([v[..., 0] * .5 + .5, v[..., 1] * .5 + .5, depth]) * 255).astype(np.uint8)).save(ROOT + '/assets/kiyi/arazi_n.png', optimize=True)

# ---------------- yürünebilirlik: engele işaretli uzaklık (metre), bölge içi 0,5 m ızgara
deep = (H < WATER - .75) & (dr < 17); solid = block | deep | cliff
sdf = np.clip(distance_transform_edt(~solid) - distance_transform_edt(solid) + np.where(solid, .5, -.5), -8, 8) * CELL
o0 = int(PAD / CELL); M = int(SIZE / CELL)
step = 4; HG = H[::step, ::step]        # 2 m ızgara: köşe örnekleri aynı noktadan (hücre merkezi) alınır
hgrid = gaussian_filter(H, .8)[::step, ::step].astype('<f4')
wk = (np.clip(sdf[o0:o0 + M, o0:o0 + M] / 4, -1, 1) * 127).round().astype(np.int8)
open(ROOT + '/data/kiyi/arazi.bin', 'wb').write(hgrid.tobytes() + wk.tobytes())
# Kuraklık Çağı (rules.json → cag): derin su yürünür olur; yapı ve kayalıklar kalır
ks = block | cliff; ks = np.clip(distance_transform_edt(~ks) - distance_transform_edt(ks) + np.where(ks, .5, -.5), -8, 8) * CELL
open(ROOT + '/data/kiyi/kurak.bin', 'wb').write((np.clip(ks[o0:o0 + M, o0:o0 + M] / 4, -1, 1) * 127).round().astype(np.int8).tobytes())

# ---------------- otlar ve sazlar: [x, z, dönüş, ölçek] düz diziler, 20 m karolar halinde
def scatter(n, dens, smin, smax, seed):
    r = np.random.default_rng(seed); x = r.uniform(-10, 250, n); z = r.uniform(-10, 250, n); ix = ((x + PAD) / CELL).astype(int); iz = ((z + PAD) / CELL).astype(int)
    k = r.random(n) < dens[iz, ix]; tiles = {}
    for a, b, c, d in zip(x[k], z[k], r.uniform(0, 6.28, k.sum()), r.uniform(smin, smax, k.sum())): tiles.setdefault('%d_%d' % (a // 24, b // 24), []).extend([round(float(a), 2), round(float(b), 2), round(float(c), 2), round(float(d), 2)])
    return tiles
dry = (H > WATER + .12) & ~block & (rock < .4); gg = np.clip(green * 1.25 - .15, 0, 1) * dry * (pd > .2)
sc = {'cimen': scatter(110000, gg * .8, .55, 1.15, 1), 'kuru': scatter(45000, dry * (pd > .4) * (.05 + .22 * smooth(.2, 1.4, noise(8, 81))) * (flat > 1), .5, 1.0, 2),
      'saz': scatter(90000, (reed > .4) * smooth(25, 15, dr) * (H > WATER - .55) * (pd > .8) * (spit > 4) * ~block * .5 + (dc > 1.5) * (dc < 3.0) * (pd > 1.5) * (dr > 15) * .22, .8, 1.35, 3)}

json.dump({'props': props, 'scatter': sc}, open(ROOT + '/data/kiyi/props.json', 'w'), separators=(',', ':'))
json.dump({'layout_sha256': hashlib.sha256(open(LAY, 'rb').read()).hexdigest(), 'pad': PAD, 'cell': CELL, 'grid': hgrid.shape[0], 'gridStep': step * CELL, 'walk': M, 'water': WATER,
    'riverMid': [[round(float(a), 1), round(float(b), 1)] for a, b in river[::12]]}, open(ROOT + '/data/kiyi/bake.json', 'w'))

# ---------------- mini harita
base = np.array([206, 170, 118.]); C = np.ones((N, N, 3)) * base + (dune * 7)[..., None]
def mix(c, m): global C; C = C * (1 - m[..., None]) + np.array(c, float) * m[..., None]
mix((122, 128, 62), np.clip(green, 0, 1) * .85); mix((236, 208, 158), patika * .9); mix((104, 74, 56), rock); mix((44, 108, 132), smooth(WATER + .1, WATER - .3, H)); mix((28, 74, 104), smooth(-1.2, -2.6, H))
lit = np.clip(1 + (-gx - gz) * .35, .6, 1.4); C *= lit[..., None]
im = Image.fromarray(np.clip(C, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(im); Q = lambda x, z: ((x + PAD) / CELL, (z + PAD) / CELL)
for i, (w, col) in enumerate([(46, (138, 88, 56)), (32, (166, 110, 70)), (18, (190, 134, 88)), (6, (40, 92, 160))]): d.rectangle([Q(zp[0] - w / 2, zp[1] - w / 2), Q(zp[0] + w / 2, zp[1] + w / 2)], fill=col, outline=(92, 58, 38), width=2)
for p in props:
    if p['k'] in ('ev', 'harabe_a', 'harabe_b', 'harabe_c'): d.rectangle([Q(p['x'] - 3.6, p['z'] - 3.6), Q(p['x'] + 3.6, p['z'] + 3.6)], fill=(164, 108, 70), outline=(96, 62, 42))
    if p['k'] == 'hurma': x, z = Q(p['x'], p['z']); d.ellipse([x - 4, z - 4, x + 4, z + 4], fill=(82, 100, 42))
im.crop((o0, o0, o0 + M, o0 + M)).resize((512, 512), Image.LANCZOS).save(ROOT + '/assets/kiyi/mini.png', optimize=True)

print('props', len(props), {k: sum(1 for p in props if p['k'] == k) for k in sorted({p['k'] for p in props})}); print({k: sum(len(v) for v in t.values()) // 4 for k, t in sc.items()}, 'H', H.min(), H.max(), 'grid', hgrid.shape)
# erişilebilirlik: bütün ilgi noktaları başlangıçtan yürünebilir olmalı
from scipy.ndimage import label
lab, _ = label(sdf > .55); start = at(lab, cx, cz - 4); bad = []
for p in L['pois'] + L['minor']:
    x, z = p['pos']; i, j = int((z + PAD) / CELL), int((x + PAD) / CELL); w = lab[i - 5:i + 6, j - 5:j + 6]
    if not (w == start).any(): bad.append(p.get('id') or p.get('type') or p['kind'])
print('ulaşılamayan:', bad)
