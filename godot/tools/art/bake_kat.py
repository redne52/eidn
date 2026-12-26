#!/usr/bin/env python3
# Edin — Yedi Kat arenalarını pişirir (bake_bolge.py ile aynı çıktı biçimi). Tek haritada beş ayrı çukur: dört köşede kat
# arenaları, ortada patron alanı. Arenalar arası kaya kütlesidir; sahne yalnız ejderhayı taşır, yeniden yüklenmez.
#   python3 godot/tools/art/bake_kat.py   → godot/data/kat/, godot/assets/kat/, godot/data/kat_layout.json
import os, json, hashlib, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); ID = 'kat'; SEED = 71
SIZE, PAD, CELL, WATER = 240, 60, .5, -.42; N = int((SIZE + 2 * PAD) / CELL); rs = np.random.default_rng(SEED)
for d in ('data', 'assets'): os.makedirs(f'{ROOT}/{d}/{ID}', exist_ok=True)
AR = [dict(id='avlu', ad='Sütunlu Avlu', pos=[52, 52], r=19), dict(id='kristal', ad='Kristal Oyuk', pos=[188, 52], r=19), dict(id='arsiv', ad='Ölüler Arşivi', pos=[52, 188], r=19),
      dict(id='kemik', ad='Kemik Bahçesi', pos=[188, 188], r=19), dict(id='taht', ad='Taht Alanı', pos=[120, 120], r=23)]
zz, xx = (np.mgrid[0:N, 0:N] + .5) * CELL - PAD
def noise(s, k): a = gaussian_filter(np.random.default_rng(SEED * 100 + k).standard_normal((N, N)), s / CELL, mode='wrap'); return a / a.std()
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
out = np.full((N, N), 999.0)            # arena kenarına uzaklık (artı: dışarıda)
for a in AR: out = np.minimum(out, np.hypot(xx - a['pos'][0], zz - a['pos'][1]) - a['r'])
door = np.full((N, N), 999.0)           # kapı girintisi: kuzey kenarında 9 m genişlik
for a in AR: door = np.minimum(door, np.maximum(np.abs(xx - a['pos'][0]) - 4.8, np.abs(zz - (a['pos'][1] - a['r'])) - 3.4))
e = np.minimum(out + noise(5, 1) * 1.0 + noise(2, 2) * .35, door)
H = (noise(9, 3) * .16 + noise(3, 4) * .06) * smooth(0, -5, e) + np.where(e > 0, smooth(0, 4.5, e) * (9 + noise(8, 5) * 2.2) + np.minimum(6, np.maximum(0, e - 4) * .3), 0)
props = []; block = np.zeros((N, N), bool)
def add(k, x, z, yaw=0.0, s=1.0, r=0.0): 
    props.append(dict(k=k, x=round(float(x), 2), z=round(float(z), 2), yaw=round(float(yaw), 3), s=round(float(s), 3)))
    if r > 0: block[np.hypot(xx - x, zz - z) < r] = True
def ring(a, kinds, n, rad, face=True, jit=0.0, skip=.42, **kw):
    for i in range(n):
        t = 2 * np.pi * (i + .5) / n - np.pi / 2
        if abs((t + np.pi / 2 + np.pi) % (2 * np.pi) - np.pi) < skip: continue      # kapının önü açık
        if abs((t - np.pi / 2 + np.pi) % (2 * np.pi) - np.pi) < .5: continue      # girişte kameranın önü açık
        k, s, r = kinds[i % len(kinds)]; q = rad + rs.uniform(-jit, jit); x, z = a['pos'][0] + np.cos(t) * q, a['pos'][1] + np.sin(t) * q
        add(k, x, z, np.arctan2(-np.cos(t), -np.sin(t)) if face else rs.uniform(0, 6.28), s * rs.uniform(.92, 1.08), r * s)
A, B, C, D, E = AR
ring(A, [('sutun', 1.15, .95), ('sutun', 1.15, .95), ('sutun_kirik', 1.1, .9)], 14, 16.4); ring(A, [('lamba', 1, .6)], 5, 14.0)
for dx, dz, k in ((-6.5, -3, 'sutun_kirik'), (7, 4.5, 'sutun'), (-5.5, 7.5, 'sutun')): add(k, A['pos'][0] + dx, A['pos'][1] + dz, rs.uniform(0, 6), 1, .95)
ring(B, [('kristal_a', 1.7, .9), ('dev_mantar', .8, .4), ('kristal_b', 1.5, .8), ('kristal_a', 1.2, .9)], 20, 16.6, False, .9); ring(B, [('kristal_b', .7, 0)], 9, 13.5, False, 1.5)
for dx, dz, k, s in ((-7, 2, 'kristal_a', 1.5), (6, -4.5, 'dev_mantar', .95), (4.5, 7.5, 'kristal_a', 1.1)): add(k, B['pos'][0] + dx, B['pos'][1] + dz, rs.uniform(0, 6), s, .85 * s)
ring(C, [('mavi_duvar', .62, 0), ('raf', 1, 0)], 12, 17.6, skip=.5); ring(C, [('lamba', 1, .6)], 5, 13.6)
for dx, dz, k, y in ((-6.5, 1.5, 'lahit', .5), (6.8, -2, 'lahit', -.4), (6.2, 8.2, 'lahit', 1.2)): add(k, C['pos'][0] + dx, C['pos'][1] + dz, y, 1, 1.5)
ring(D, [('kuru_agac', .9, .6), ('dikit_a', 1.3, .8), ('kafatasi', .9, 1.8), ('dikit_a', 1.0, .8)], 13, 16.2, True, .6); ring(D, [('lamba', 1, .6)], 3, 13.8)
for dx, dz, y, s in ((-6.5, -1, .3, .85), (7, 5, 1.2, .75)):
    x, z = D['pos'][0] + dx, D['pos'][1] + dz; add('kaburga', x, z, y, s)
    for q in (-1, 1):
        for j in (-3, -1, 1, 3): u, v = q * 1.8 * s, j * 1.15 * s; block[np.hypot(xx - (x + u * np.cos(y) + v * np.sin(y)), zz - (z - u * np.sin(y) + v * np.cos(y))) < .55] = True
ring(E, [('lamba', 1.15, .7), ('sutun', 1.4, 1.2), ('sancak', 1.1, .3), ('sutun', 1.4, 1.2)], 16, 20.2, skip=.5)
for s in (-1, 1): add('lamassu', E['pos'][0] + s * 9.5, E['pos'][1] - 19.0, 0, .8, 3.0)
for a in AR:
    x, z = a['pos'][0], a['pos'][1] - a['r'] - .4; add('gecit', x, z, 0, 1); block[(zz < z + 1.5) & (np.abs(xx - x) < 9) & (zz > z - 12)] = True; a['kapi'] = [x, round(z + 3.4, 2)]; a['giris'] = [x, a['pos'][1] + a['r'] - 8]
for i in range(900):       # çeper kayaları: kenarın düz görünmesini kırar
    x, z = rs.uniform(20, 220, 2); ee = e[int((z + PAD) / CELL), int((x + PAD) / CELL)]; dd = door[int((z + PAD) / CELL), int((x + PAD) / CELL)]
    if -1.4 < ee < 1.0 and dd > 2.5 and all((p['x'] - x) ** 2 + (p['z'] - z) ** 2 > 7 for p in props): s = rs.uniform(1.0, 2.6); add('kaya_' + 'abc'[rs.integers(3)], x, z, rs.uniform(0, 6.28), s, s * .8)
cliff = e > .4
patika = np.zeros((N, N)); green = np.zeros((N, N))
for a, p, g in ((A, .95, .1), (B, .2, .95), (C, .9, .15), (D, .15, .55), (E, 1, 0)):
    d = np.hypot(xx - a['pos'][0], zz - a['pos'][1]); patika = np.maximum(patika, smooth(a['r'] - 1, a['r'] - 5, d + noise(3, 6) * 1.6) * p); green = np.maximum(green, smooth(a['r'] + 2, a['r'] - 3, d) * np.clip(.5 + noise(5, 7) * .5, 0, 1) * g)
gz, gx = np.gradient(H, CELL); rock = np.clip(np.maximum(smooth(.6, 1.1, np.hypot(gx, gz)) * (H > .8), smooth(-.3, 2, e)), 0, 1)
bd = distance_transform_edt(~block) * CELL; ao = np.clip((1 - .5 * np.exp(-bd / 1.1)) * (1 - .35 * smooth(-4, 0, e) * (e < 0)), .35, 1.05)
AS = f'{ROOT}/assets/{ID}'
Image.fromarray((np.clip(np.dstack([patika, green * (1 - patika * .5), rock, ao]), 0, 1) * 255).astype(np.uint8)).save(AS + '/karisim.png', optimize=True)
gz, gx = np.gradient(H + noise(1.1, 8) * .012, CELL); v = np.dstack([-gx, -gz, np.ones((N, N))]); v /= np.linalg.norm(v, axis=2, keepdims=True)
Image.fromarray((np.dstack([v[..., 0] * .5 + .5, v[..., 1] * .5 + .5, np.zeros((N, N))]) * 255).astype(np.uint8)).save(AS + '/arazi_n.png', optimize=True)
solid = block | cliff; sdf = np.clip(distance_transform_edt(~solid) - distance_transform_edt(solid) + np.where(solid, .5, -.5), -8, 8) * CELL
o0, M, step = int(PAD / CELL), int(SIZE / CELL), 4; hg = gaussian_filter(H, .8)[::step, ::step].astype('<f4')
open(f'{ROOT}/data/{ID}/arazi.bin', 'wb').write(hg.tobytes() + (np.clip(sdf[o0:o0 + M, o0:o0 + M] / 4, -1, 1) * 127).round().astype(np.int8).tobytes())
sc = {'cimen': {}, 'kuru': {}, 'saz': {}}
for kind, w, cnt in (('cimen', B, 700), ('kuru', D, 520), ('kuru', A, 160)):
    for i in range(cnt):
        t, q = rs.uniform(0, 6.283), w['r'] * np.sqrt(rs.random()); x, z = w['pos'][0] + np.cos(t) * q, w['pos'][1] + np.sin(t) * q
        if not solid[int((z + PAD) / CELL), int((x + PAD) / CELL)]: sc[kind].setdefault('%d_%d' % (x // 24, z // 24), []).extend([round(float(c), 2) for c in (x, z, rs.uniform(0, 6.28), rs.uniform(.6, 1.2))])
lay = {'id': ID, 'name': 'Yedi Kat — iniş arenaları', 'size': [SIZE, SIZE], 'units': 'metre. x doğuya, z güneye. Godot dünyası: x-120, z-120.', 'arenas': AR, 'pois': [], 'minor': []}
json.dump(lay, open(f'{ROOT}/data/kat_layout.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
json.dump({'props': props, 'scatter': sc}, open(f'{ROOT}/data/{ID}/props.json', 'w'), separators=(',', ':'))
json.dump({'layout_sha256': hashlib.sha256(open(f'{ROOT}/data/kat_layout.json', 'rb').read()).hexdigest(), 'pad': PAD, 'cell': CELL, 'grid': hg.shape[0], 'gridStep': step * CELL, 'walk': M, 'water': -30, 'riverMid': []}, open(f'{ROOT}/data/{ID}/bake.json', 'w'))
print(len(props), 'nesne'); 
for a in AR:
    for k in ('kapi', 'giris', 'pos'): x, z = a[k]; print(a['id'], k, round(float(sdf[int((z + PAD) / CELL), int((x + PAD) / CELL)]), 1), end='  ')
    print()
