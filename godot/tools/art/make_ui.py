#!/usr/bin/env python3
# Edin — Arayüz simgeleri ve süsleri (özgün, kodla çizilir). Çıktı: godot/assets/ui/*.png (beyaz + saydam; renk oyunda verilir)
import os, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'ui')); os.makedirs(OUT, exist_ok=True); K = 4; N = 128 * K
def new(): im = Image.new('L', (N, N)); return im, ImageDraw.Draw(im)
def P(pts): return [(x * K, y * K) for x, y in pts]
def bez(a, b, c, n=24): return [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * b[0] + t * t * c[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * b[1] + t * t * c[1]) for t in [i / n for i in range(n + 1)]]
def save(n, im, size=128):
    a = im.resize((size, size), Image.LANCZOS); rgb = Image.new('L', a.size, 255); Image.merge('RGBA', (rgb, rgb, rgb, a)).save(f'{OUT}/{n}.png', optimize=True)
def crescent(d, a, m1, m2, c, f=255): d.polygon(P(bez(a, m1, c) + bez(c, m2, a)), fill=f)
def stroke(d, a, m, c, w):   # uçları sivri kavisli iz
    pts = bez(a, m, c, 40); L = []; R = []
    for i, p in enumerate(pts):
        q = pts[min(i + 1, 40)]; o = pts[max(i - 1, 0)]; dx, dy = q[0] - o[0], q[1] - o[1]; l = math.hypot(dx, dy) or 1; r = w * math.sin(math.pi * min(1, i / 40 * .9 + .04)) ** .8; L.append((p[0] - dy / l * r, p[1] + dx / l * r)); R.append((p[0] + dy / l * r, p[1] - dx / l * r))
    d.polygon(P(L + R[::-1]), fill=255)
im, d = new()                       # pençe: üç yırtık
for o, k in ((-25, 8), (2, 0), (29, 8)): stroke(d, (74 + o, 10 + k), (66 + o, 66), (32 + o, 118 - k), 8)
save('pence', im)
im, d = new()                       # ağır: çarpma yıldızı + büyük yırtık
d.polygon(P([(64 + math.cos(i * math.pi / 9 - .2) * (58 if i % 2 == 0 else 30) * (1 if i % 4 else .86), 66 + math.sin(i * math.pi / 9 - .2) * (58 if i % 2 == 0 else 30) * (1 if i % 4 else .86)) for i in range(18)]), fill=255); d.ellipse(P([(44, 46), (84, 86)]), fill=0); d.polygon(P([(64, 44), (76, 66), (64, 88), (52, 66)]), fill=255)
save('agir', im)
im, d = new()                       # kaçın: kanat
d.polygon(P(bez((14, 96), (24, 22), (112, 18)) + bez((112, 18), (104, 40), (90, 52)) + bez((90, 52), (92, 62), (74, 70)) + bez((74, 70), (74, 82), (54, 84)) + bez((54, 84), (44, 100), (14, 96))), fill=255)
for a, b, c in (((28, 88), (50, 50), (98, 34)), ((34, 90), (56, 66), (82, 56)), ((30, 93), (48, 82), (64, 76))): d.line(P(bez(a, b, c)), fill=0, width=4 * K)
save('kanat', im)
def flame(s=1.0, dx=0, dy=0, f=255, d=None): q = lambda p: ((p[0] - 64) * s + 64 + dx, (p[1] - 70) * s + 70 + dy); d.polygon(P([q(p) for p in bez((64, 116), (12, 112), (30, 62)) + bez((30, 62), (40, 74), (46, 66)) + bez((46, 66), (40, 34), (72, 10)) + bez((72, 10), (66, 40), (88, 52)) + bez((88, 52), (92, 46), (90, 38)) + bez((90, 38), (122, 106), (64, 116))]), fill=f)
im, d = new(); flame(d=d); flame(.45, 2, 22, 0, d); save('alev', im)
im, d = new()                       # iksir
d.rounded_rectangle(P([(52, 12), (76, 24)]), 4 * K, fill=255); d.polygon(P([(56, 24), (72, 24), (72, 46)] + bez((72, 46), (108, 62), (102, 92)) + bez((102, 92), (96, 116), (64, 116)) + bez((64, 116), (32, 116), (26, 92)) + bez((26, 92), (20, 62), (56, 46))), fill=255); d.polygon(P(bez((36, 82), (50, 72), (64, 82)) + bez((64, 82), (78, 92), (92, 80)) + bez((92, 80), (92, 107), (64, 107)) + bez((64, 107), (38, 107), (36, 82))), fill=70); save('iksir', im)
im, d = new()                       # bandaj: çapraz sargı
def band(d, a, f, w=17, L=54):
    c, n = math.cos(a), math.sin(a); d.polygon(P([(64 + c * x - n * y, 64 + n * x + c * y) for x, y in ((-L, -w), (L, -w), (L + 5, 0), (L, w), (-L, w), (-L - 5, 0))]), fill=f)
band(d, math.pi * .25, 255); band(d, -math.pi * .25, 0, 21, 62); band(d, -math.pi * .25, 255)
for q in (-36, -24, 24, 36): x, y = 64 + q * .707, 64 - q * .707; d.ellipse(P([(x - 4, y - 4), (x + 4, y + 4)]), fill=0)
d.rounded_rectangle(P([(58, 50), (70, 78)]), 2 * K, fill=0); d.rounded_rectangle(P([(50, 58), (78, 70)]), 2 * K, fill=0); save('bandaj', im)
im, d = new()                       # panzehir: uzun şişe ve yaprak
d.rounded_rectangle(P([(48, 8), (80, 22)]), 4 * K, fill=255); d.rectangle(P([(53, 22), (75, 42)]), fill=255); d.rounded_rectangle(P([(32, 38), (96, 118)]), 18 * K, fill=255)
d.polygon(P(bez((46, 102), (44, 60), (84, 54)) + bez((84, 54), (86, 98), (46, 102))), fill=0); d.line(P(bez((44, 106), (58, 86), (76, 64))), fill=255, width=4 * K); save('panzehir', im)
im, d = new()                       # çanta
d.arc(P([(42, 10), (86, 62)]), 180, 360, fill=255, width=8 * K); d.rounded_rectangle(P([(18, 38), (110, 112)]), 18 * K, fill=255); d.line(P(bez((20, 62), (64, 92), (108, 62))), fill=0, width=5 * K); d.ellipse(P([(56, 68), (72, 84)]), fill=0); save('canta', im)
im, d = new()                       # harita
d.polygon(P([(14, 28), (46, 16), (82, 30), (114, 18), (114, 98), (82, 112), (46, 98), (14, 110)]), fill=255); d.line(P([(46, 16), (46, 98)]), fill=0, width=4 * K); d.line(P([(82, 30), (82, 112)]), fill=0, width=4 * K); d.line(P(bez((24, 90), (50, 40), (100, 60))), fill=0, width=5 * K); save('harita', im)
im, d = new()                       # menü: rozet çarkı
for i in range(8): a = i * math.pi / 4; c, s = math.cos(a), math.sin(a); d.polygon(P([(64 + c * x - s * y, 64 + s * x + c * y) for x, y in ((30, -13), (54, -9), (54, 9), (30, 13))]), fill=255)
d.ellipse(P([(26, 26), (102, 102)]), fill=255); d.ellipse(P([(46, 46), (82, 82)]), fill=0); save('menu', im)
im, d = new()                       # el: etkileşim
d.rounded_rectangle(P([(38, 58), (96, 112)]), 18 * K, fill=255)
for i, (x, y) in enumerate(((40, 26), (55, 16), (70, 20), (84, 32))): d.rounded_rectangle(P([(x, y), (x + 12, 80)]), 6 * K, fill=255)
d.polygon(P(bez((42, 98), (16, 76), (16, 62)) + bez((16, 62), (30, 58), (44, 78))), fill=255); save('el', im)
im, d = new()                       # şekel: tartı taşı halkası
d.ellipse(P([(14, 14), (114, 114)]), fill=255); d.ellipse(P([(25, 25), (103, 103)]), fill=60); d.polygon(P([(64 + math.cos(-math.pi / 2 + i * math.pi / 8) * (34 if i % 2 == 0 else 13), 64 + math.sin(-math.pi / 2 + i * math.pi / 8) * (34 if i % 2 == 0 else 13)) for i in range(16)]), fill=255); save('sekel', im)
im, d = new(); d.polygon(P(bez((64, 8), (112, 66), (92, 96)) + bez((92, 96), (64, 130), (36, 96)) + bez((36, 96), (16, 66), (64, 8))), fill=255); d.polygon(P(bez((64, 48), (84, 76), (74, 94)) + bez((74, 94), (64, 104), (54, 94)) + bez((54, 94), (44, 76), (64, 48))), fill=90); save('oz', im)
im, d = new(); d.polygon(P([(64, 8), (100, 64), (64, 120), (28, 64)]), fill=255); save('isaret', im)
# Ruh Kapısı: kemer ve içine giren ok
im, d = new(); d.pieslice(P([(18, 10), (110, 102)]), 180, 360, fill=255); d.rectangle(P([(18, 55), (110, 116)]), fill=255); d.pieslice(P([(34, 26), (94, 86)]), 180, 360, fill=0); d.rectangle(P([(34, 55), (94, 117)]), fill=0)
d.polygon(P([(64, 44), (86, 72), (72, 72), (72, 104), (56, 104), (56, 72), (42, 72)]), fill=255); save('kapi', im)
im, d = new(); d.polygon(P([(64, 14), (104, 110), (64, 88), (24, 110)]), fill=255); save('ok', im)
# ekipman yuvaları: boynuzluk, boyunluk, göğüslük, bacaklık, kuyruk bıçağı, tılsım (pençe ve kanat yukarıda)
im, d = new(); [d.polygon(P(bez(m((44, 62)), m((6, 58)), m((14, 8))) + bez(m((14, 8)), m((26, 38)), m((56, 40))))  , fill=255) for m in (lambda q: q, lambda q: (128 - q[0], q[1]))]
d.polygon(P(bez((34, 70), (36, 34), (64, 32)) + bez((64, 32), (92, 34), (94, 70)) + [(90, 104), (76, 116), (72, 84), (56, 84), (52, 116), (38, 104)]), fill=255); d.polygon(P([(44, 72), (60, 78), (58, 84), (44, 80)]), fill=0); d.polygon(P([(84, 72), (68, 78), (70, 84), (84, 80)]), fill=0); d.line(P([(64, 36), (64, 74)]), fill=0, width=3 * K); save('y_migfer', im)
im, d = new()
for i in range(4): y = 18 + i * 24; w = 26 + i * 8; d.polygon(P(bez((64 - w, y), (64, y + 22), (64 + w, y)) + bez((64 + w + 4, y + 17), (64, y + 42), (64 - w - 4, y + 17))), fill=255)
save('y_boyun', im)
im, d = new(); d.polygon(P([(20, 22), (44, 12)] + bez((44, 12), (64, 34), (84, 12)) + [(108, 22), (112, 50), (98, 56)] + bez((98, 56), (100, 92), (64, 118)) + bez((64, 118), (28, 92), (30, 56)) + [(16, 50)]), fill=255)
d.line(P([(64, 34), (64, 108)]), fill=0, width=3 * K); [d.line(P(bez((36, y), (64, y + 14), (92, y))), fill=0, width=3 * K) for y in (54, 70, 86)]; save('y_gogus', im)
im, d = new(); d.polygon(P(bez((34, 10), (62, 4), (92, 12)) + bez((92, 12), (98, 46), (80, 74)) + [(82, 92), (112, 100), (114, 116), (30, 116)] + bez((30, 116), (52, 92), (46, 72)) + bez((46, 72), (28, 44), (34, 10))), fill=255); [d.line(P(bez((36, y), (62, y + 10), (92, y))), fill=0, width=3 * K) for y in (30, 48, 66)]; d.line(P([(50, 100), (46, 116)]), fill=0, width=3 * K); d.line(P([(78, 100), (78, 116)]), fill=0, width=3 * K); save('y_bacak', im)
im, d = new(); stroke(d, (10, 112), (96, 124), (70, 40), 11); d.polygon(P(bez((70, 62), (40, 30), (84, 6)) + bez((84, 6), (122, 34), (84, 60))), fill=255); d.line(P([(80, 16), (78, 52)]), fill=0, width=3 * K); save('y_kuyruk', im)
im, d = new(); d.arc(P([(30, 2), (98, 70)]), 150, 390, fill=255, width=6 * K); d.ellipse(P([(28, 46), (100, 118)]), fill=255); d.ellipse(P([(37, 55), (91, 109)]), fill=0); d.polygon(P(bez((42, 82), (64, 56), (86, 82)) + bez((86, 82), (64, 108), (42, 82))), fill=255); d.ellipse(P([(56, 74), (72, 90)]), fill=0); save('y_tilsim', im)
im, d = new(); d.rounded_rectangle(P([(18, 14), (110, 114)]), 14 * K, fill=255)
for i in range(4):
    for j in range(4): x, y = 32 + j * 18 + (i % 2) * 6, 30 + i * 20; d.polygon(P([(x, y), (x + 11, y + 4), (x, y + 8), (x + 3, y + 4)]), fill=0); d.line(P([(x + 5, y + 4), (x + 5, y + 14)]), fill=0, width=2 * K)
save('tablet', im)
# ---- panel (9 parça): koyu kil zemin, tunç çerçeve, köşe süsü
def panel(name, S=192, fill=(20, 14, 11), a=232, edge=(196, 146, 78), corner=True):
    M = S * 4; im = Image.new('RGBA', (M, M)); d = ImageDraw.Draw(im); d.rounded_rectangle((8, 8, M - 8, M - 8), 40, fill=(*fill, a)); g = np.asarray(im).astype(float); yy = np.linspace(1.25, .8, M)[:, None, None]; g[..., :3] = np.clip(g[..., :3] * yy, 0, 255); rs = np.random.default_rng(2); im = Image.fromarray(g.astype('uint8')); d = ImageDraw.Draw(im)
    d.rounded_rectangle((8, 8, M - 8, M - 8), 40, outline=(40, 24, 12, 255), width=16); d.rounded_rectangle((14, 14, M - 14, M - 14), 34, outline=(*edge, 255), width=7); d.rounded_rectangle((34, 34, M - 34, M - 34), 20, outline=(*edge, 90), width=3)
    if corner:
        for sx in (0, 1):
            for sy in (0, 1):
                f = lambda x, y: (M - x if sx else x, M - y if sy else y)
                d.polygon([f(10, 10), f(96, 10), f(76, 26), f(40, 40), f(26, 76), f(10, 96)], fill=(*edge, 255)); d.polygon([f(20, 20), f(66, 20), f(20, 66)], fill=(38, 62, 150, 255)); d.line([f(20, 20), f(66, 20), f(20, 66), f(20, 20)], fill=(240, 206, 130, 255), width=4)
    im.resize((S, S), Image.LANCZOS).save(f'{OUT}/{name}.png', optimize=True)
panel('panel'); panel('panel_ince', 96, (22, 15, 12), 205, (166, 122, 66), False); panel('dugme', 96, (62, 38, 22), 245, (214, 164, 90), False); panel('dugme_bas', 96, (104, 62, 28), 250, (255, 214, 130), False)
# ---- yuvarlak düğme çerçevesi ve mini harita halkası
def ring(name, S, r_in, spikes, a_fill):
    M = S * 4; c = M / 2; im = Image.new('RGBA', (M, M)); d = ImageDraw.Draw(im); R = c - 10
    if a_fill: d.ellipse((c - R + 14, c - R + 14, c + R - 14, c + R - 14), fill=(24, 15, 11, a_fill))
    for i in range(spikes): a = i / spikes * math.tau; d.regular_polygon((c + math.cos(a) * (R - 12), c + math.sin(a) * (R - 12), M * .028), 4, rotation=-math.degrees(a), fill=(214, 164, 90, 255))
    d.ellipse((c - R + 8, c - R + 8, c + R - 8, c + R - 8), outline=(52, 30, 15, 255), width=int(M * .05)); d.ellipse((c - R + 16, c - R + 16, c + R - 16, c + R - 16), outline=(214, 164, 90, 255), width=int(M * .018)); d.ellipse((c - R + 34 + M * .012, c - R + 34 + M * .012, c + R - 34 - M * .012, c + R - 34 - M * .012), outline=(120, 80, 40, 255), width=int(M * .01))
    im.resize((S, S), Image.LANCZOS).save(f'{OUT}/{name}.png', optimize=True)
ring('halka', 192, .8, 4, 190); ring('pusula', 256, .9, 8, 0)
# ---- karartma: ekran kenarı (hasar/atmosfer)
y, x = np.mgrid[-1:1:128j, -1:1:128j]; v = np.clip((np.sqrt(x * x * .8 + y * y * .8) - .55) / .6, 0, 1) ** 1.8; Image.merge('RGBA', [Image.new('L', (128, 128), 255)] * 3 + [Image.fromarray((v * 255).astype('uint8'))]).save(f'{OUT}/kenar.png')
print('tamam', len(os.listdir(OUT)))
