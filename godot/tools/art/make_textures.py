#!/usr/bin/env python3
# Edin — Döşenebilir yüzey dokularını ve efekt görüntülerini üretir (özgün, kodla boyanmış).
# Gerekir: numpy, scipy, pillow.   Kullanım: python3 godot/tools/art/make_textures.py
import os, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'tex'); os.makedirs(OUT, exist_ok=True)
N = 512
rs = np.random.default_rng(7)

def norm(a): a = a - a.min(); return a / (a.max() + 1e-9)
def blur(a, s): return gaussian_filter(a, s, mode='wrap')
def noise(s, n=N, aniso=None):
    return norm(gaussian_filter(rs.standard_normal((n, n)), aniso if aniso else s, mode='wrap'))
def fbm(s, oct=5, n=N, gain=.5):
    a = np.zeros((n, n)); g = 1
    for i in range(oct):
        if s / 2**i < .5: break
        x = gaussian_filter(rs.standard_normal((n, n)), s / 2**i, mode='wrap'); a += g * x / x.std(); g *= gain
    return norm(a)
def worley(k, n=N, jitter=None):
    pts = rs.random((k, 2)) if jitter is None else jitter
    t = cKDTree(pts, boxsize=1.0); yy, xx = np.mgrid[0:n, 0:n] / n
    d, i = t.query(np.stack([xx.ravel(), yy.ravel()], 1), k=2)
    return d[:, 0].reshape(n, n), d[:, 1].reshape(n, n), i[:, 0].reshape(n, n)
def warp(a, amt, s=20):
    n = a.shape[0]; dx = (noise(s, n) - .5) * amt * 2; dy = (noise(s, n) - .5) * amt * 2
    yy, xx = np.mgrid[0:n, 0:n]
    return a[(yy + dy).astype(int) % n, (xx + dx).astype(int) % n]
def grad(h, stops):
    h = np.clip(h, 0, 1); xs = [s[0] for s in stops]; cs = np.array([s[1] for s in stops], float)
    return np.stack([np.interp(h, xs, cs[:, c]) for c in range(3)], -1)
def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    v = np.stack([-dx, dy, np.ones_like(h)], -1); v /= np.linalg.norm(v, axis=-1, keepdims=True)
    return v * .5 + .5
def save(name, rgb, a=None):
    im = np.clip(rgb * 255 if rgb.max() <= 1.01 else rgb, 0, 255).astype(np.uint8)
    if a is not None: im = np.dstack([im, np.clip(a * 255, 0, 255).astype(np.uint8)])
    Image.fromarray(im).save(f'{OUT}/{name}.png', optimize=True)
def shade(h, k=2.0):   # elle boyanmış his: sol üstten hafif ışık
    return np.clip(1 + (h - np.roll(np.roll(h, 2, 0), 2, 1)) * k, .7, 1.3)[..., None]

# --- kum: rüzgâr dalgaları + ince tane
yy, xx = np.mgrid[0:N, 0:N] / N
w = fbm(60, 4)
rip = .5 + .5 * np.sin(2 * np.pi * (yy * 9 + xx * 2 + (w - .5) * 1.6)); rip = rip ** 1.6
rip *= norm(blur(noise(40), 6)) * .8 + .2
grain = noise(.7)
h = norm(rip * .55 + fbm(40) * .5 + grain * .09)
c = grad(h, [(0, (164, 130, 92)), (.35, (189, 156, 114)), (.7, (209, 179, 137)), (1, (228, 204, 165))]) * shade(h, 1.5)
d1, d2, idx = worley(70); peb = np.zeros_like(d1, bool)
c = np.where(peb[..., None], c * .72, c)
save('kum', c); save('kum_n', normal(blur(h, .8), 5))
# --- patika: çatlak kerpiç toprak
d1, d2, idx = worley(60); e = warp(d2 - d1, 5, 12); crack = np.clip(e / .022, 0, 1) ** .6
cell = rs.random(60)[idx]
h = norm(crack * .8 + fbm(30) * .35 + cell * .12 + grain * .05)
c = grad(norm(fbm(35) * .6 + cell * .4), [(0, (158, 128, 98)), (.5, (184, 153, 118)), (1, (208, 180, 144))]) * (.62 + .38 * crack[..., None]) * shade(h, .9)
save('patika', c); save('patika_n', normal(blur(h, 1), 5))
# --- çimen zemin
a = np.zeros((N, N)); 
im = Image.new('RGB', (N, N), (92, 104, 48)); dr = ImageDraw.Draw(im)
for i in range(9000):
    x, y = rs.random(2) * N; L = rs.uniform(8, 22); an = rs.normal(-1.57, .55); t = i / 9000
    col = tuple(int(v * (.62 + .5 * t) * rs.uniform(.9, 1.1)) for v in ((128, 140, 58) if rs.random() > .25 else (166, 156, 76)))
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            if -30 < x + ox < N + 30 and -30 < y + oy < N + 30: dr.line([x + ox, y + oy, x + ox + np.cos(an) * L, y + oy + np.sin(an) * L], fill=col, width=2)
g = np.asarray(im, float); g = g * (.85 + .3 * fbm(50)[..., None])
gl = norm(blur(g.mean(-1), .8)); save('cimen', g); save('cimen_n', normal(gl, 4))
# --- kaya: katmanlı uçurum
st = norm(np.sin(2 * np.pi * (yy * 7 + (fbm(50) - .5) * 1.3)) * .5 + fbm(12, 4) * .5)
d1, d2, idx = worley(26); fac = warp(d2 - d1, 14, 18); edge = np.clip(fac / .05, 0, 1)
pl = rs.random(26)[idx]
h = norm(st * .35 + pl * .55 + edge * .35 + fbm(18) * .45)
c = grad(norm(h + fbm(60) * .3), [(0, (84, 58, 44)), (.4, (132, 95, 70)), (.7, (170, 127, 92)), (1, (205, 164, 121))]) * (.7 + .3 * edge[..., None]) * shade(h, 1.6)
save('kaya', c); save('kaya_n', normal(blur(h, 1), 9))
# --- tuğlalar (kerpiç, sırlı mavi)
def bricks(rows, cols, mortar, wob):
    wx = (noise(14) - .5) * wob; wy = (noise(14) - .5) * wob
    v = (yy + wy) * rows; r = np.floor(v).astype(int); u = (xx + wx) * cols + (r % 2) * .5; q = np.floor(u).astype(int)
    fu = u - q; fv = v - r; m = mortar
    ex = np.minimum(fu, 1 - fu) / (m * cols / rows * .5 + 1e-6) ; ey = np.minimum(fv, 1 - fv) / (m + 1e-6)
    e = np.clip(np.minimum(ex, ey), 0, 1); ident = ((r % rows) * 131 + (q % cols) * 71)
    tone = np.random.default_rng(3).random(100000)[ident % 100000]
    return e, tone
e, t = bricks(12, 6, .13, .012)
h = norm(e ** .5 * .8 + fbm(8) * .35 + t * .25)
c = grad(norm(t * .7 + fbm(40) * .5), [(0, (152, 103, 66)), (.5, (186, 134, 88)), (1, (216, 168, 116))])
c = c * (.6 + .4 * e[..., None] ** .7) * (.86 + .28 * fbm(6)[..., None]) * shade(h, 1.0); save('kerpic', c); save('kerpic_n', normal(blur(h, 1.1), 7))
e, t = bricks(12, 6, .09, .004)
h = norm(e ** .4 + fbm(10) * .12)
c = grad(norm(t * .75 + fbm(30) * .35), [(0, (18, 44, 110)), (.5, (28, 72, 156)), (1, (54, 118, 196))])
wear = (fbm(10) > .73)[..., None]; c = np.where(wear, np.array([186, 148, 104]) * (.8 + .4 * fbm(5)[..., None]), c)
c = np.where((e < .55)[..., None], np.array([196, 158, 96]) * .75, c) * shade(h, .8); save('sirli', c); save('sirli_n', normal(blur(h, .8), 5))
# --- kireçtaşı (lamassu, sütun)
d1, d2, idx = worley(14); cr = np.clip(warp(d2 - d1, 16, 14) / .012, 0, 1)
h = norm(fbm(24) * .7 + cr * .5 + noise(1.2) * .1)
c = grad(fbm(50), [(0, (176, 156, 124)), (.5, (205, 187, 152)), (1, (229, 214, 182))]) * (.68 + .32 * cr[..., None]) * shade(h, 1.6); save('tas', c); save('tas_n', normal(blur(h, .8), 6))
# --- ahşap / palmiye gövdesi
gr = norm(gaussian_filter(rs.standard_normal((N, N)), (40, 1.6), mode='wrap')); h = norm(gr + .4 * norm(gaussian_filter(rs.standard_normal((N, N)), (90, 7), mode='wrap')))
c = grad(h, [(0, (70, 44, 28)), (.5, (116, 78, 48)), (1, (164, 120, 78))]) * shade(h, 1); save('ahsap', c); save('ahsap_n', normal(blur(h, .8), 6))
ring = (yy * 14 + .12 * np.abs(((xx * 8) % 1) - .5)) % 1
h = norm(ring ** 1.5 * .8 + gr * .35); c = grad(norm(h + fbm(30) * .3), [(0, (66, 46, 32)), (.5, (122, 92, 62)), (1, (176, 142, 100))]); save('govde', c); save('govde_n', normal(blur(h, 1), 7))
# --- tunç
h = fbm(16); d1, d2, idx = worley(120); dent = blur(np.clip(1 - d1 / .05, 0, 1), 3); h2 = norm(h * .4 - dent * .5)
c = grad(norm(h2 + fbm(40) * .4), [(0, (86, 54, 26)), (.5, (158, 104, 48)), (1, (214, 158, 80))]); pat = np.clip((fbm(12) - .66) * 6, 0, 1)[..., None]; c = c * (1 - pat * .6) + np.array([74, 134, 112]) * pat * .6
save('tunc', c); save('tunc_n', normal(blur(h2, 1), 5))

# --- bitki şeritleri (alfa): 4 sütun: çimen, kuru çimen, saz, hurma yaprağı
S = 4; W, H = 1024, 512
def strip(draw):
    im = Image.new('RGBA', (256 * S, H * S), (0, 0, 0, 0)); draw(ImageDraw.Draw(im)); return im.resize((256, H), Image.LANCZOS)
def blade(d, x, base, L, lean, w, c0, c1, n=14):
    p = []; 
    for i in range(n + 1):
        t = i / n; p.append((x + lean * t * t, base - L * t * (1 - .12 * abs(lean) / 400 * t), w * (1 - t) ** .7))
    for i in range(n):
        a, b = p[i], p[i + 1]; t = i / n; col = tuple(int(c0[k] * (1 - t) + c1[k] * t) for k in range(3)) + (255,)
        d.polygon([(a[0] - a[2], a[1]), (a[0] + a[2], a[1]), (b[0] + b[2], b[1]), (b[0] - b[2], b[1])], fill=col)
        d.polygon([(a[0], a[1]), (a[0] + a[2], a[1]), (b[0] + b[2], b[1]), (b[0], b[1])], fill=tuple(int(v * .84) for v in col[:3]) + (255,))
def dgrass(c0, c1, cnt, hmin, hmax):
    def f(d):
        for i in range(cnt):
            k = rs.uniform(.8, 1.15); blade(d, (q0 := rs.uniform(150, 874)), H * S - 2, rs.uniform(hmin, hmax) * H * S * (1 - .5 * abs(q0 - 512) / 400), rs.normal((q0 - 512) * .35, 90), rs.uniform(13, 20), [v * k for v in c0], [min(255, v * k) for v in c1])
    return f
def reeds(d):
    for i in range(13):
        k = rs.uniform(.8, 1.1); blade(d, rs.uniform(240, 780), H * S - 2, rs.uniform(.55, .9) * H * S, rs.normal(0, 150), rs.uniform(9, 16), (74 * k, 88 * k, 36 * k), (168 * k, 164 * k, 84 * k))
    for i in range(6):
        x = rs.uniform(300, 720); L = rs.uniform(.72, .93) * H * S; lean = rs.normal(0, 60); blade(d, x, H * S - 2, L, lean, 7, (110, 104, 52), (150, 128, 74))
        tx, ty = x + lean, H * S - 2 - L; d.rounded_rectangle([tx - 17, ty - 10, tx + 17, ty + 190], 17, fill=(112, 66, 36, 255)); d.rounded_rectangle([tx - 17, ty - 10, tx - 3, ty + 190], 9, fill=(148, 92, 52, 255))
def frond(d):
    cx = 512
    for i in range(46):
        t = i / 45; y = H * S - 40 - t * (H * S - 140); L = 440 * np.sin(np.pi * (.12 + .86 * t) ** .8) + 40; k = .8 + .35 * t
        for s in (-1, 1):
            col = tuple(int(v * k * rs.uniform(.88, 1.1)) for v in ((104, 122, 48) if s < 0 else (82, 100, 40))) + (255,)
            tipx, tipy = cx + s * L, y - L * .62; d.polygon([(cx, y + 13), (cx + s * L * .5, y - L * .24 + 15), (tipx, tipy), (cx + s * L * .5, y - L * .34 - 9), (cx, y - 13)], fill=col)
    d.polygon([(cx - 13, H * S), (cx + 13, H * S), (cx + 3, 60), (cx - 3, 60)], fill=(150, 132, 74, 255))
at = Image.new('RGBA', (W, H))
for i, f in enumerate([dgrass((92, 96, 44), (172, 170, 84), 17, .4, .97), dgrass((150, 118, 68), (222, 194, 126), 14, .35, .95), reeds, frond]): at.paste(strip(f), (i * 256, 0))
arr = np.asarray(at, float); al = arr[..., 3]; rgb = arr[..., :3].copy()   # kenar taşması: şeffaf bölgeye yakın renk
w0 = (al > 40).astype(float); num = np.stack([gaussian_filter(rgb[..., k] * w0, 8) for k in range(3)], -1); den = gaussian_filter(w0, 8)[..., None] + 1e-4
fill = num / den; rgb = np.where((al > 40)[..., None], rgb, np.where(den > 1e-3, fill, np.array([120, 120, 60]))); save('bitki', rgb, al / 255)

# --- efekt görüntüleri (gri ton + alfa)
def fx(name, a, n=256): save('fx_' + name, np.ones(a.shape + (3,)), np.clip(a, 0, 1))
n = 256; y2, x2 = np.mgrid[0:n, 0:n]; u = (x2 - n / 2 + .5) / (n / 2); v = (y2 - n / 2 + .5) / (n / 2); r = np.hypot(u, v); th = np.arctan2(v, u)
fx('parlama', np.clip(1 - r, 0, 1) ** 2.2)
sm = fbm(30, 5, n) * np.clip(1.15 - r * 1.25, 0, 1) ** .8; fx('duman', np.clip(sm * 1.7 - .12, 0, 1))
fl = fbm(24, 5, n); fx('alev', np.clip(((1 - r) * 1.5 + (fl - .55) * 1.3) * np.clip((1 - r) * 4, 0, 1), 0, 1) ** 1.3)
sp = np.clip(1 - r, 0, 1) ** 1.2 * (np.clip(1 - np.abs(u) * 14, 0, 1) + np.clip(1 - np.abs(v) * 14, 0, 1)) + np.clip(1 - r * 3.2, 0, 1) ** 1.5; fx('kivilcim', sp)
rays = norm(np.interp((th + np.pi) / (2 * np.pi) * 64, np.arange(65), np.r_[(q := rs.random(64) ** 2.5), q[0]])); fx('carpma', np.clip(1.05 - r / (.35 + .65 * rays), 0, 1) ** .7 + np.clip(1 - r * 2.6, 0, 1))
# pençe izi: hilal şeritler (saldırı yayı)
arc = np.zeros((n, n))
for k, R0 in enumerate((.62, .75, .88)):
    wd = .055 * np.clip(np.cos((th + .1 * k) * .72), 0, 1) ** 1.6; arc = np.maximum(arc, np.clip(1 - np.abs(r - R0) / (wd + 1e-4), 0, 1) * (np.abs(th) < 2.0))
fx('pence', arc)
fx('halka', np.clip(1 - np.abs(r - .86) / .07, 0, 1) + np.clip(1 - np.abs(r - .74) / .02, 0, 1) * .7 * (np.sin(th * 12) > -.2))
lf = np.clip(1 - (np.abs(u) / (.42 * np.clip(1 - v * v, 0, 1) ** .8 + 1e-3)), 0, 1) ** .4; fx('yaprak', lf)
# --- su: iki kanallı normal + köpük gürültüsü (rg normal, b köpük)
h = norm(fbm(16, 4) + .5 * fbm(40, 3)); nn = normal(h, 9); d1, d2, _ = worley(90); foam = np.clip(1 - warp(d2 - d1, 5, 10) / .03, 0, 1)
save('su', np.stack([nn[..., 0], nn[..., 1], norm(blur(foam, .7))], -1)); save('gurultu', np.stack([fbm(50), fbm(20), fbm(6)], -1))
print('tamam', sorted(os.listdir(OUT)))
# ---- balık/yılan pulu (canavar derisi; renk köşe renginden gelir)
def pul(rows=12):
    y, x = np.mgrid[0:N, 0:N] / N * rows; h = np.zeros((N, N))
    for r in range(-2, rows + 3):
        for off in (0,):
            cy = r; cx = np.floor(x - (r % 2) * .5) + .5 + (r % 2) * .5
            d = np.sqrt(((x - cx) * 1.0) ** 2 + ((y - cy) * .72) ** 2); s = np.clip(1 - d / .78, 0, 1) * (y >= cy - .15)
            h = np.where(s > 0, np.maximum(h * (y < cy + .0), 0) + 0, h); h = np.where(s > 0, .35 + .65 * s ** .6 * np.clip(1.15 - (y - cy) * .55, 0, 1), h)
    return norm(blur(h, 1.0))
h = pul(); c = np.repeat((.58 + .5 * h * (.8 + .2 * fbm(20)))[..., None], 3, -1) * 255; save('pul', np.clip(c, 0, 255)); save('pul_n', normal(h, 7))
