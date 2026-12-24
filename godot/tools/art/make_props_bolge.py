#!/usr/bin/env python3
# Edin — Bozkır ve Derin Edin yapıları (make_props.py'nin kurucusuyla). Çıktı: godot/assets/props/<ad>.glb
#   v/bin/python godot/tools/art/make_props_bolge.py [ad ...]
import sys, math, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_props as M
from make_props import B, R, Vector, crenel, walls, rubble, jar, beams, kart, noise
tau = math.tau; pi = math.pi
def yazit(b, x, y, z0, z1, w, n):       # taşa kazılı parlayan işaretler
    for i in range(n): z = z0 + (z1 - z0) * i / max(1, n - 1); b.box((x + R.uniform(-w, w), y, z), (R.uniform(.1, .28), .05, .07), 'mantar', rot=(0, R.choice((0, .8, -.8)), 0), bev=0)
def dikitler():
    for ad, h, w in (('dikit_a', 4.6, 1.25), ('dikit_b', 3.3, 1.5)):
        b = B(); b.box((0, 0, h / 2), (w, .8, h), 'tas', rot=(.03, .04, 0), bev=.12, sub=3, jit=.16, taper=.74); yazit(b, 0, -.46, h * .3, h * .8, .22, 7); rubble(b, 6, 1.1, 'tas'); b.out(ad)
    b = B()
    for s in (-1, 1): b.box((s * 1.7, 0, 2.3), (1.1, 1.0, 4.6), 'tas', rot=(0, s * -.03, 0), bev=.12, sub=3, jit=.14, taper=.86)
    b.box((0, 0, 4.95), (5.1, 1.15, .95), 'tas', bev=.12, sub=3, jit=.13); yazit(b, 0, -.62, 4.9, 5.0, 1.6, 11); rubble(b, 8, 2.4, 'tas'); b.out('dikit_kemer')
def kule():
    b = B(); walls(b, 7.4, 7.4, 6.2, .9, 0, .12, 'tas')
    b.box((0, 0, 3.1), (6, 6, .3), 'ahsap', bev=.03); t = B
    def ust(x0, y0, x1, y1, h):
        n = 7
        for i in range(n):
            q = (i + .5) / n; hh = h * (.55 + .6 * R.random()); b.box((x0 + (x1 - x0) * q, y0 + (y1 - y0) * q, 6.1 + hh / 2), (abs(x1 - x0) / n + .85 * (x0 == x1), abs(y1 - y0) / n + .85 * (y0 == y1), hh), 'kerpic', bev=.06)
    ust(-3.3, -3.3, 3.3, -3.3, 1.6); ust(-3.3, 3.3, 3.3, 3.3, 5.0); ust(-3.3, -3.3, -3.3, 3.3, 4.2); ust(3.3, 0, 3.3, 3.3, 2.8)
    b.tube([(-2.6, 2.6, 6), (-2.6, 2.6, 13.2)], .11, 'ahsap', 7)
    for s in (1, -1): b.quad([(-2.55, 2.6 - .03 * s, 13), (-.6, 2.2 - .03 * s, 12.7), (-.9, 2.3 - .03 * s, 11.2), (-2.55, 2.6 - .03 * s, 11.4)][::s], [(0, 1), (1, 1), (1, 0), (0, 0)][::s], 'bez_kirmizi')
    for i in range(8): b.box((3.95, -2.6 + i * .55, .35 + i * .42), (1.0, .55, .3), 'tas', bev=.04)
    for z in (3.4, 5.9): b.box((0, 0, z), (7.7, 7.7, .28), 'sirli', bev=.03)
    rubble(b, 26, 5.4, 'tas'); jar(b, -4.4, -3, .9); b.out('kule', aodist=3.5)
def agaclar():
    b = B(); b.tube([(0, 0, -.2), (.1, 0, 1.2), (.35, .1, 2.4)], lambda t: .34 - .12 * t, 'govde', 9)
    for i in range(6):
        a = i / 6 * tau + .3; q = R.uniform(1.5, 2.5); b.tube([(.35, .1, 2.3), (.35 + math.cos(a) * q * .5, .1 + math.sin(a) * q * .5, 3.4), (.35 + math.cos(a) * q, .1 + math.sin(a) * q, 4.0)], lambda t: .15 - .1 * t, 'govde', 6)
        b.ico((.35 + math.cos(a) * q, .1 + math.sin(a) * q, 4.25), R.uniform(1.15, 1.6), 'yesil', 2, .3, 1.4, (1, 1, .38))
    b.ico((.35, .1, 4.65), 1.9, 'yesil', 2, .3, 1.4, (1, 1, .36))
    for i in range(26): a = R.uniform(0, tau); q = R.uniform(.6, 3.3); kart(b, (.35 + math.cos(a) * q, .1 + math.sin(a) * q, 4.2 + R.uniform(-.25, .3)), R.uniform(.7, 1.0), R.uniform(0, 3.1), 1)
    b.out('akasya', aodist=1.6)
    b = B(); b.tube([(0, 0, -.2), (.15, .05, 1.4), (-.1, .1, 2.8), (.15, 0, 4.0)], lambda t: .36 - .2 * t, 'govde', 9)
    def dal(p, a, el, L, r, k):
        d = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el))); q = [Vector(p), Vector(p) + d * L * .5 + Vector((0, 0, .1 * L)), Vector(p) + d * L + Vector((R.uniform(-.2, .2), R.uniform(-.2, .2), .3 * L))]
        b.tube(q, lambda t: r * (1 - .7 * t), 'govde', 5)
        if k: 
            for s in (-1, 1): dal(q[1 + (s > 0)], a + s * R.uniform(.4, .9), el + R.uniform(-.1, .5), L * .6, r * .5, k - 1)
    for z, a in ((1.9, .4), (2.4, 2.6), (3.0, 4.5), (3.5, 1.4), (3.9, 5.6)): dal((0, .07, z), a, .5, R.uniform(1.2, 1.8), .13, 2)
    b.out('kuru_agac')
    # Kişkanu: ışıklı ulu ağaç
    b = B(); b.tube([(0, 0, -.3), (.3, 0, 3), (-.2, .3, 6), (.2, 0, 9)], lambda t: 1.7 - 1.0 * t + (.7 if t < .05 else 0), 'govde', 14)
    for i in range(9): a = i / 9 * tau; b.tube([(math.cos(a) * 1.1, math.sin(a) * 1.1, 1.4), (math.cos(a) * 2.4, math.sin(a) * 2.4, .4), (math.cos(a + .3) * 4.6, math.sin(a + .3) * 4.6, -.15)], lambda t: .5 - .4 * t, 'govde', 7)
    for i in range(11):
        a = i / 11 * tau * 1.62; z = 5.4 + i * .36; q = R.uniform(4.2, 6.2) - i * .16; e = Vector((math.cos(a) * q, math.sin(a) * q, z + 2.2)); b.tube([(0, 0, z), (math.cos(a) * q * .5, math.sin(a) * q * .5, z + 1.6), e], lambda t: .42 - .33 * t, 'govde', 7)
        b.ico(e + Vector((0, 0, .6)), R.uniform(1.6, 2.2), 'yaprak_isik', 2, .35, 1.3, (1, 1, .55)); b.ico(e * .72 + Vector((0, 0, z * .28 + 1.6)), 1.3, 'yaprak_isik', 2, .35, 1.3, (1, 1, .5))
        for j in range(3): p = e + Vector((R.uniform(-1.2, 1.2), R.uniform(-1.2, 1.2), -.4)); L = R.uniform(.8, 2.4); b.tube([p, p - Vector((0, 0, L))], .02, 'yesil', 4); b.ico(p - Vector((0, 0, L + .15)), .2, 'mantar', 1, 0, smooth=True)
    b.ico((0, 0, 10.6), 2.6, 'yaprak_isik', 2, .35, 1.3, (1, 1, .6)); b.out('kiskanu', aodist=2.5)
def kemikler():
    b = B(); b.tube([(0, -5 + i, .7 + .5 * math.sin(i / 10 * pi)) for i in range(11)], lambda t: .3 - .12 * t, 'kemik', 8)
    for i in range(7):
        y = -4 + i * 1.15; h = 3.4 * math.sin((i + 1.6) / 8.6 * pi)
        for s in (-1, 1):
            if (i, s) in ((3, 1), (5, -1)): b.tube([(s * .2, y, 1.1), (s * 1.0, y, 1.7), (s * 1.4, y, 1.9)], lambda t: .19 - .08 * t, 'kemik', 6); continue
            b.tube([(s * .2, y, 1.1), (s * 1.5, y, h * .8 + .5), (s * 2.0, y + .1, h * .62), (s * 1.75, y + .2, .1), (s * 1.5, y + .2, -.2)], lambda t: .2 - .09 * t, 'kemik', 6)
    b.out('kaburga')
    b = B(); b.ico((0, 0, .85), 1.0, 'kemik', 3, .08, sc=(.95, 1.0, .85), smooth=True); b.box((0, -1.2, .5), (1.0, 1.6, .75), 'kemik', bev=.2, taper=.7)
    for s in (-1, 1): b.ico((s * .48, -.75, 1.0), .28, 'koyu', 1, 0, smooth=True); b.ico((s * .2, -1.98, .62), .13, 'koyu', 1, 0); b.tube([(s * .8, 0, 1.3), (s * 1.9, -.2, 1.6), (s * 2.5, -.6, 2.3), (s * 2.45, -.8, 3.0)], lambda t: .27 * (1 - t) + .03, 'kemik', 8)
    b.out('kafatasi')
def yuva():
    b = B()
    for i in range(150): a = R.uniform(0, tau); q = R.uniform(4.6, 6.6); z = R.uniform(.1, 1.9) * (1 - abs(q - 5.6) * .4); L = R.uniform(1.8, 3.6); d = a + pi / 2 + R.uniform(-.45, .45); c = Vector((math.cos(a) * q, math.sin(a) * q, z)); v = Vector((math.cos(d), math.sin(d), R.uniform(-.22, .22))) * L / 2; b.tube([c - v, c + v], R.uniform(.07, .16), 'govde', 5)
    b.lathe([(5.4, .1), (3.5, .35), (.1, .25)], 'hasir', n=20)
    for x, y in ((-.8, .4), (.7, .9), (.2, -.7)): b.ico((x, y, .95), .72, 'altin' if x > .5 else 'tas', 2, 0, sc=(.8, .8, 1.1), smooth=True)
    for i in range(12): a = R.uniform(0, tau); q = R.uniform(4.4, 6.4); b.box((math.cos(a) * q, math.sin(a) * q, 2.1), (.22, 1.9, .05), 'altin' if i % 3 else 'sirli', rot=(R.uniform(.3, 1.1), R.uniform(-.4, .4), a), bev=0)
    b.ico((2.6, -1.4, .5), .5, 'kemik', 1, .1); b.out('yuva', aodist=1.4)
def yurt():
    b = B(); b.lathe([(3.1, 0), (3.2, 1.9), (1.7, 3.2), (.5, 3.7), (.5, 3.85)], 'bez', n=16, smooth=False); b.lathe([(3.24, 1.5), (3.27, 1.85)], 'bez_kirmizi', n=16, smooth=False); b.box((0, -3.12, 1.0), (1.25, .25, 2.0), 'koyu', bev=0)
    for s in (-1, 1): b.box((s * .72, -3.2, 1.05), (.16, .2, 2.1), 'ahsap', bev=.03)
    for i in range(8): a = i / 8 * tau + .4; b.tube([(math.cos(a) * 3.2, math.sin(a) * 3.2, 1.9), (math.cos(a) * 4.3, math.sin(a) * 4.3, 0)], .025, 'hasir', 4)
    b.box((0, -3.9, .03), (2.2, 1.5, .06), 'bez_kirmizi', bev=0); jar(b, 2.1, -3.3, .9); jar(b, 2.6, -2.9, .7); b.out('yurt')
# ---------------------------------------------------------------- Derin Edin
def aslan(b, x, y, z, s=1.0, k=1):     # altın aslan kabartması (−y'ye bakar duvarda)
    b.ico((x, y - .07, z), .5 * k, 'altin', 2, .06, sc=(1.45, .28, .72), smooth=True); b.ico((x - s * .78 * k, y - .13, z + .32 * k), .38 * k, 'altin', 2, .1, sc=(1, .5, 1.05), smooth=True)
    for lx in (-.5, -.22, .32, .56): b.box((x - s * lx * k, y - .04, z - .55 * k), (.14 * k, .16, .62 * k), 'altin', bev=.03)
    b.tube([(x + s * .65 * k, y - .05, z + .1), (x + s * k, y - .08, z + .35 * k), (x + s * .9 * k, y - .08, z + .8 * k)], .06 * k, 'altin', 6)
def istar():
    b = B()
    for s in (-1, 1):
        x = s * 6.4; b.box((x, 0, 6.5), (5.2, 5.6, 13), 'sirli', bev=.12, sub=1, taper=.95); b.box((x, 0, .6), (5.8, 6.2, 1.2), 'tas', bev=.1)
        for z in (3.6, 9.8, 13): b.box((x, 0, z), (5.5, 5.9, .34), 'altin', bev=.05)
        crenel(b, 5.0, 5.4, 13.2, 5, 'sirli', .85, 1.4)
        for z in (2.4, 5.4, 8.1): aslan(b, x, -2.78 + z * .008, z, s, 1.45)
        b.lathe([(.5, 0), (.3, .5), (.3, 2.0), (.8, 2.5), (.9, 2.8), (.6, 2.7)], 'tunc', (s * 3.1, -4.1, 0), 12); b.ico((s * 3.1, -4.1, 2.75), .55, 'kor_mavi', 1)
    n = 15; r0 = 3.4; r1 = 4.9; zc = 6.2
    for i in range(n): a = pi * (i + .5) / n; b.box((math.cos(a) * (r0 + r1) / 2, 0, zc + math.sin(a) * (r0 + r1) / 2), (r1 - r0, 4.4, pi * (r0 + r1) / 2 / n * 1.03), 'altin' if i % 2 else 'sirli', rot=(0, -a, 0), bev=.04)
    b.box((0, 0, 11.9), (8, 4.4, 1.7), 'sirli', bev=.08); b.box((0, 0, 12.8), (8.3, 4.7, .3), 'altin', bev=.04); crenel(b, 8, 4.4, 13, 6, 'sirli', .85, 1.2)
    for s in (-1, 1): aslan(b, s * 1.6, -2.22, 11.9, -s, .9)
    b.out('istar_kapisi', aodist=3.5)
    b = B(); b.box((0, 0, 2.7), (8.2, 1.7, 5.4), 'sirli', bev=.06, sub=2, taper=.98); b.box((0, 0, .4), (8.2, 2.2, .8), 'tas', bev=.06)
    for z in (1.5, 4.6): b.box((0, 0, z), (8.24, 1.86, .2), 'altin', bev=.02)
    aslan(b, -1.9, -.86, 3.0, 1, 1.1); aslan(b, 2.1, -.86, 3.0, 1, 1.1)
    for i in range(7): b.box((-3.5 + i * 1.17, 0, 5.75), (.75, 1.3, .7), 'sirli', bev=.03)
    b.out('mavi_duvar')
    b = B(); b.box((0, 0, 1.4), (8.0, 1.7, 2.8), 'sirli', bev=.1, sub=3, jit=.22, taper=.93); b.box((-2.4, 0, 3.3), (3, 1.6, 1.8), 'sirli', bev=.1, sub=2, jit=.25, taper=.7); b.box((0, 0, .4), (8.2, 2.2, .8), 'tas', bev=.06); rubble(b, 24, 3.6, 'sirli'); b.out('mavi_duvar_kirik')
def isiklar():
    for ad, n, h in (('kristal_a', 7, 3.0), ('kristal_b', 5, 1.5)):
        b = B()
        for i in range(n):
            a = i / n * tau; q = 0 if i == 0 else R.uniform(.35, .8) * h * .35; L = h * (1 if i == 0 else R.uniform(.4, .75)); r = L * .13; tl = 0 if i == 0 else R.uniform(.2, .55)
            b.lathe([(r * .7, -.3), (r, L * .3), (r * .85, L * .74), (.01, L)], 'kristal', (math.cos(a) * q, math.sin(a) * q, 0), 6, rot=(-math.sin(a) * tl, math.cos(a) * tl, 0), smooth=False)
        for i in range(5): b.ico((R.uniform(-.8, .8), R.uniform(-.8, .8), 0), R.uniform(.25, .5), 'kaya', 1, .2, cuts=4)
        b.out(ad, ao=False)
    b = B()
    for x, y, s in ((0, 0, 1), (1.3, .5, .55), (-.9, .9, .4)):
        b.tube([(x, y, -.1), (x + .1 * s, y, 1.5 * s), (x, y + .1, 3.0 * s)], lambda t: (.32 - .14 * t) * s, 'mantar_sap', 9); b.lathe([(.2 * s, 2.7 * s), (1.5 * s, 2.75 * s), (1.65 * s, 2.95 * s), (1.35 * s, 3.4 * s), (.6 * s, 3.75 * s), (.01, 3.82 * s)], 'mantar_deri', (x, y, 0), 16); b.lathe([(.22 * s, 2.68 * s), (1.5 * s, 2.72 * s), (1.4 * s, 2.66 * s), (.22 * s, 2.5 * s)], 'mantar', (x, y, 0), 16)
        for i in range(6): a = i * 1.05; b.ico((x + math.cos(a) * 1.05 * s, y + math.sin(a) * 1.05 * s, 3.42 * s), .13 * s, 'mantar', 1, 0, sc=(1, 1, .5), smooth=True)
    b.out('dev_mantar')
    b = B(); b.box((0, 0, .2), (.9, .9, .4), 'tas', bev=.06); b.lathe([(.16, .4), (.1, .7), (.1, 2.6), (.18, 2.8), (.5, 3.1), (.55, 3.3), (.4, 3.25)], 'tunc', n=12); b.lathe([(.14, 1.4), (.14, 1.7)], 'sirli', n=12); b.ico((0, 0, 3.3), .36, 'kor_mavi', 1, .2); b.out('lamba')
def mezarlar():
    b = B(); b.box((0, 0, .3), (3.2, 1.8, .6), 'tas', bev=.08); b.box((0, 0, .95), (2.7, 1.2, .8), 'sirli', bev=.05); b.box((.15, .1, 1.5), (2.85, 1.35, .3), 'altin', rot=(0, 0, .12), bev=.08); b.ico((-.95, .1, 1.72), .32, 'altin', 2, .05, sc=(1, .8, .6), smooth=True); b.tube([(-.6, .1, 1.7), (.4, .1, 1.72), (1.2, .1, 1.66)], lambda t: .32 - .14 * t, 'altin', 8, flat=.7); b.out('lahit')
    b = B()
    for x in (-1.9, 0, 1.9): b.box((x, 0, 1.6), (.22, .8, 3.2), 'ahsap', bev=.03)
    for k in range(4):
        z = .25 + k * .85; b.box((0, 0, z), (4.0, .8, .1), 'ahsap', bev=.01)
        for i in range(11):
            if R.random() < .82: b.box((-1.7 + i * .34, R.uniform(-.12, .12), z + .28), (.22, .3, R.uniform(.32, .48)), 'kil', rot=(R.uniform(-.1, .1), R.uniform(-.12, .12), 0), bev=.03)
    b.box((1.2, -.9, .12), (.5, .4, .12), 'kil', rot=(.1, 0, .5), bev=.03); b.out('raf')
    # Son Kapı: Kur'un eşiği — taş halka, içinde karanlık ışık
    b = B(); n = 22
    for i in range(n): a = i / n * tau; b.box((math.cos(a) * 5.6, 0, 5.4 + math.sin(a) * 5.6), (1.5, 1.8, 1.72), 'altin' if i % 4 == 0 else 'sirli', rot=(0, -a, 0), bev=.08)
    for i in range(7): a = i / 7 * tau + pi / 2; b.ico((math.cos(a) * 5.6, -1.0, 5.4 + math.sin(a) * 5.6), .42, 'kristal', 1, 0, smooth=False)
    for i in range(24): a0, a1 = i / 24 * tau, (i + 1) / 24 * tau; b.quad([(0, .1, 5.4), (math.cos(a0) * 5, .1, 5.4 + math.sin(a0) * 5), (math.cos(a1) * 5, .1, 5.4 + math.sin(a1) * 5)], [(.5, .5), (.5 + math.cos(a0) * .5, .5 + math.sin(a0) * .5), (.5 + math.cos(a1) * .5, .5 + math.sin(a1) * .5)], 'portal')
    for i in range(4): b.box((0, -.3 - i * .7, .35 - i * .09), (10 - i * .4, 3.4, .5 - i * .1), 'tas', bev=.05)
    for s in (-1, 1): b.box((s * 7.6, 0, 3.4), (2, 2, 6.8), 'sirli', bev=.08, taper=.8); b.ico((s * 7.6, 0, 7.4), .7, 'kor_mavi', 1, .15)
    b.out('son_kapi', aodist=2.5)
JOBS = {'dikit': dikitler, 'kule': kule, 'agac': agaclar, 'kemik': kemikler, 'yuva': yuva, 'yurt': yurt, 'istar': istar, 'isik': isiklar, 'mezar': mezarlar}
for k in (sys.argv[1:] or JOBS): JOBS[k]()
