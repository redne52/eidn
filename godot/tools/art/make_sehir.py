#!/usr/bin/env python3
# Edin — Kapı Şehri: dört yapının üçer parçası ve halk. Her seviye bir öncekinin üstüne eklenir (sehir_<yapı>_<seviye>.glb).
# Arsa 7,8 × 7,8 m; ön yüz −y (glTF +z). make_props.py'nin kurucusunu kullanır. Çıktı: godot/assets/props/
#   v/bin/python godot/tools/art/make_sehir.py [ad ...]
import sys, math, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_props as M
from make_props import B, R, Vector, crenel, walls, rubble, jar, beams, kart
tau = math.tau; pi = math.pi
def direk(b, x, y, h, r=.11, m='ahsap'): b.tube([(x, y, 0), (x, y, h)], r, m, 7)
def bez(b, x0, x1, y0, y1, z0, z1, m='bez'):   # gölgelik: arkada z0, önde z1; iki yüzlü malzeme
    n = 6
    for i in range(n):
        a, c = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n; s0, s1 = [-.12 * math.sin(pi * t) for t in (i / n, (i + 1) / n)]
        b.quad([(a, y0, z0 + s0), (c, y0, z0 + s1), (c, y1, z1 + s1), (a, y1, z1 + s0)], [(i / n, 1), ((i + 1) / n, 1), ((i + 1) / n, 0), (i / n, 0)], m if i % 2 == 0 else 'bez')
def boga(b, x, y, z, s=1):   # tunç boğa başı arması
    b.ico((x, y, z), .34 * s, 'tunc', 2, .05, sc=(.85, .8, 1.15), smooth=True); b.ico((x, y - .24 * s, z - .24 * s), .2 * s, 'tunc', 1, .05, smooth=True)
    for q in (-1, 1): b.tube([(x + q * .2 * s, y, z + .2 * s), (x + q * .62 * s, y - .05, z + .38 * s), (x + q * .66 * s, y - .12, z + .85 * s)], lambda t: .1 * s * (1 - t * .85), 'altin', 7)
def flama(b, x, y, h=4.6, m='bez_kirmizi'):
    direk(b, x, y, h, .06); b.tube([(x - .5, y, h - .3), (x + .5, y, h - .3)], .04, 'ahsap', 6); b.lathe([(.01, -.05), (.22, -.03), (.22, .03), (.01, .05)], 'altin', (x, y, h + .12), 12, rot=(pi / 2, 0, 0))
    for s in (1, -1): b.quad([(x - .45, y - .02 * s, h - .35), (x + .45, y - .02 * s, h - .35), (x + .38, y - .02 * s, h - 2.0), (x - .38, y - .02 * s, h - 2.0)][::s], [(0, 1), (1, 1), (1, 0), (0, 0)][::s], m)

def ocak():
    b = B(); b.box((0, 0, .07), (7.4, 7.4, .16), 'patika', bev=.04)
    b.box((0, 3.3, 1.5), (7.2, .55, 3.0), 'kerpic', bev=.05, sub=2, jit=.05)
    for s in (-1, 1): b.box((s * 3.35, 1.3, 1.25), (.55, 3.6, 2.5), 'kerpic', bev=.05, sub=2, jit=.05)
    for x in (-3.2, 0, 3.2): direk(b, x, -1.9, 3.1, .13)
    for x in (-2.4, -.8, .8, 2.4): b.tube([(x, 3.4, 3.05), (x, -2.4, 3.2)], .1, 'govde', 7)
    b.tube([(-3.6, -1.9, 3.12), (3.6, -1.9, 3.12)], .12, 'govde', 7); b.box((0, .6, 3.3), (7.2, 5.9, .14), 'hasir', rot=(-.025, 0, 0), bev=.03)
    # ocak: kubbeli fırın, ağzında kor
    b.lathe([(1.25, .1), (1.3, .75), (1.1, 1.5), (.65, 2.05), (.4, 2.25)], 'kerpic', (-1.7, 1.9, 0), 16); b.box((-1.7, .72, .75), (.95, .3, .85), 'koyu', bev=0); b.ico((-1.7, .85, .5), .42, 'kor', 1, .2, sc=(1, .6, .5))
    b.lathe([(.4, .1), (.36, .6)], 'govde', (.9, -.3, 0), 10); b.box((.9, -.3, .78), (1.0, .36, .26), 'tunc', bev=.05); b.lathe([(.13, 0), (.01, .42)], 'tunc', (1.38, -.3, .8), 8, rot=(0, pi / 2, 0))
    jar(b, 2.6, -.6, .9); b.box((2.5, 1.9, .5), (1.2, 1.4, .9), 'ahsap', bev=.04)
    for i in range(4): b.tube([(2.0 + i * .3, 1.4, 1.02), (2.1 + i * .3, 2.4, 1.04)], .06, 'tunc', 6)
    b.out('sehir_ocak_1')
    b = B(); b.box((-1.7, 2.5, 3.6), (1.35, 1.25, 4.6), 'kerpic', bev=.06, sub=2, jit=.04, taper=.72); b.box((-1.7, 2.5, 5.95), (1.2, 1.1, .3), 'tas', bev=.05); b.ico((-1.7, 2.5, 6.05), .36, 'kor', 1, .2, sc=(1, 1, .4))
    b.box((1.2, 3.02, 2.0), (3.6, .1, 1.6), 'ahsap', bev=.03)   # silah askısı
    for i in range(5):
        x = -.2 + i * .7; b.tube([(x, 2.92, 1.35), (x, 2.92, 2.75)], .035, 'ahsap', 5); b.lathe([(.01, .55), (.13, .2), (.05, 0)], 'tunc', (x, 2.9, 2.55), 6, sc=(1, .35, 1))
    b.lathe([(.01, -.06), (.62, -.05), (.66, .05), (.2, .1), (.01, .16)], 'tunc', (3.68, .2, 1.75), 16, rot=(0, pi / 2, 0)); b.lathe([(.01, -.06), (.62, -.05), (.66, .05), (.2, .1), (.01, .16)], 'altin', (3.68, 1.8, 1.75), 16, rot=(0, pi / 2, 0))
    bez(b, -3.4, 3.4, -2.0, -3.5, 3.1, 2.55, 'bez_kirmizi')
    for s in (-1, 1): direk(b, s * 3.35, -3.4, 2.65, .07)
    b.out('sehir_ocak_2')
    b = B(); b.box((0, -1.95, 3.75), (7.4, .5, .85), 'sirli', bev=.05); b.box((0, -1.95, 4.25), (7.7, .7, .18), 'altin', bev=.03); boga(b, 0, -2.3, 4.95, 1.25)
    for s in (-1, 1): b.lathe([(.5, .1), (.42, .4), (.36, 3.2), (.5, 3.4)], 'sirli', (s * 3.2, -2.0, 0), 12); b.lathe([(.52, 0), (.52, .2)], 'altin', (s * 3.2, -2.0, 3.35), 12); flama(b, s * 3.65, 3.5, 5.6)
    b.lathe([(.8, .1), (.85, .5), (.6, 1.1), (.3, 1.35)], 'tas', (2.4, 1.0, 0), 14); b.ico((2.4, 1.0, 1.3), .4, 'kor', 1, .15, sc=(1, 1, .45)); b.out('sehir_ocak_3')

def katip():
    b = B(); walls(b, 7, 6.2, 3.2, .5, 0); beams(b, 6.6, 5.8, 3.0, 6); b.box((0, 0, 3.3), (6.9, 6.1, .3), 'patika', bev=.05); crenel(b, 7, 6.2, 3.4, 6, 'kerpic', .6, .5, .05)
    b.box((0, -2.95, 1.3), (1.5, .3, 2.6), 'koyu', bev=0); b.box((0, -3.2, 2.7), (2.1, .22, .26), 'ahsap', bev=.03)
    for s in (-1, 1):   # tablet rafları
        b.box((s * 2.3, -3.25, 1.2), (1.7, .4, 2.0), 'ahsap', bev=.03)
        for j in range(3):
            for i in range(4): b.box((s * 2.3 - .57 + i * .38, -3.44, .55 + j * .62), (.28, .12, .42), 'kil', rot=(-.1, 0, R.uniform(-.06, .06)), bev=.03)
    jar(b, 1.2, -3.7, .6); b.out('sehir_katip_1')
    b = B(); b.box((0, .7, 4.75), (4.8, 4.2, 2.5), 'kerpic', bev=.06, sub=2, jit=.03)
    b.box((0, -1.43, 5.75), (4.85, .1, .5), 'sirli', bev=0); b.box((0, .7, 6.1), (5.1, 4.5, .22), 'tas', bev=.05)
    for x in (-1.5, 0, 1.5): b.box((x, -1.42, 4.6), (.6, .14, 1.0), 'koyu', bev=0); b.box((x, -1.5, 4.05), (.8, .2, .12), 'ahsap', bev=.02)
    bez(b, -2.6, 2.6, -3.2, -4.0, 2.95, 2.5, 'bez_kirmizi'); b.box((-2.6, -1.9, 3.8), (.9, .7, .7), 'hasir', bev=.04); jar(b, 2.7, -2.0, .7, 3.45); b.out('sehir_katip_2')
    b = B()
    for s in (-1, 1): b.lathe([(.42, 0), (.36, .3), (.3, 5.9), (.44, 6.15)], 'sirli', (s * 2.7, -1.75, 0), 12); b.lathe([(.46, 0), (.46, .22)], 'altin', (s * 2.7, -1.75, 6.1), 12)
    b.box((0, -1.6, 6.5), (6.2, .7, .35), 'altin', bev=.04); b.lathe([(.01, -.08), (.85, -.08), (.85, .08), (.01, .08)], 'altin', (0, -1.7, 7.5), 20, rot=(pi / 2, 0, 0)); b.lathe([(.01, -.1), (.55, -.1), (.55, .1), (.01, .1)], 'sirli', (0, -1.7, 7.5), 16, rot=(pi / 2, 0, 0))
    for i in range(8): a = i / 8 * tau; b.box((math.cos(a) * 1.0, -1.7, 7.5 + math.sin(a) * 1.0), (.34, .08, .12), 'altin', rot=(0, -a, 0), bev=0)
    for i in range(9): kart(b, (R.uniform(-2.2, 2.2), 2.4 + R.uniform(-.3, .3), 6.2), R.uniform(.7, 1.1), R.uniform(0, 3), 0)
    b.out('sehir_katip_3')

def bahce():
    def duvar(b, h, m):
        for s in (-1, 1): b.box((s * 3.55, 0, h / 2), (.42, 7.4, h), m, bev=.05, sub=2, jit=.04)
        b.box((0, 3.5, h / 2), (7.4, .42, h), m, bev=.05, sub=2, jit=.04)
        for s in (-1, 1): b.box((s * 2.45, -3.5, h / 2), (2.5, .42, h), m, bev=.05, sub=2, jit=.04)
    b = B(); duvar(b, .85, 'kerpic'); b.box((0, 0, .04), (6.8, 6.8, .1), 'patika', bev=0)
    for x in (-2.2, 2.2):
        for y in (-1.6, 1.4): b.box((x, y, .16), (1.9, 2.3, .28), 'govde', bev=.06, sub=1, jit=.05)
        for y in (-2.3, -1.6, -.9, .7, 1.4, 2.1):
            for q in (-.5, .1, .6): kart(b, (x + q + R.uniform(-.1, .1), y + R.uniform(-.1, .1), .28), R.uniform(.55, .8), R.uniform(0, 3), 0)
            b.ico((x + R.uniform(-.5, .5), y, .62), .08, 'cicek', 1, .1, smooth=True); b.ico((x + R.uniform(-.5, .5), y, .5), .08, 'meyve', 1, .1, smooth=True)
    jar(b, .5, 2.6, .9); jar(b, -.5, 2.8, .7); b.out('sehir_bahce_1', aodist=1.4)
    b = B()
    for s in (-1, 1):
        for y in (-2.9, 0, 2.9): direk(b, s * .85, y, 2.7, .08)
        b.tube([(s * .85, -3.1, 2.7), (s * .85, 3.1, 2.7)], .07, 'ahsap', 6)
    for i in range(8): y = -2.9 + i * .83; b.tube([(-1.2, y, 2.78), (1.2, y, 2.78)], .05, 'ahsap', 5)
    for i in range(26): kart(b, (R.uniform(-1.0, 1.0), R.uniform(-2.9, 2.9), 2.55 + R.uniform(0, .2)), R.uniform(.6, .95), R.uniform(0, 3), 0)
    for i in range(16): p = (R.uniform(-.8, .8), R.uniform(-2.7, 2.7), 2.4 + R.uniform(-.15, .1)); [b.ico((p[0] + R.uniform(-.07, .07), p[1] + R.uniform(-.07, .07), p[2] - j * .1), .07, 'meyve', 1, 0, smooth=True) for j in range(3)]
    for s in (-1, 1): b.box((s * 3.55, 0, .93), (.5, 7.45, .14), 'sirli', bev=.02)
    b.out('sehir_bahce_2', aodist=1.4)
    b = B()   # taş havuz ve ruh mantarları
    b.lathe([(1.0, 0), (1.05, .5), (.9, .55), (.85, .3), (.01, .3)], 'tas', (0, 1.9, 0), 20); b.lathe([(.84, 0), (.01, .02)], 'mantar', (0, 1.9, .42), 20); b.lathe([(.2, .3), (.14, 1.3), (.5, 1.55), (.46, 1.6), (.1, 1.5)], 'tas', (0, 1.9, 0), 14)
    for i in range(9):
        a = i / 9 * tau; x, y, s = math.cos(a) * 1.35, 1.9 + math.sin(a) * 1.3, R.uniform(.7, 1.2); b.lathe([(.07 * s, 0), (.05 * s, .36 * s)], 'mantar_sap', (x, y, 0), 7); b.lathe([(.05 * s, .33 * s), (.27 * s, .33 * s), (.2 * s, .5 * s), (.01, .58 * s)], 'mantar', (x, y, 0), 10)
    for s in (-1, 1): b.lathe([(.4, 0), (.34, .3), (.3, 2.7), (.42, 2.9)], 'sirli', (s * 1.25, -3.5, 0), 12); b.lathe([(.45, 0), (.3, .35), (.01, .55)], 'altin', (s * 1.25, -3.5, 2.88), 12)
    b.box((0, -3.5, 3.0), (2.5, .35, .3), 'altin', bev=.03); b.out('sehir_bahce_3', aodist=1.4)

def avlu():
    b = B(); b.box((0, 0, .03), (7.2, 7.2, .08), 'hasir', bev=0)
    P = [(-3.6, -3.6), (3.6, -3.6), (3.6, 3.6), (-3.6, 3.6)]
    for (x0, y0), (x1, y1) in zip(P, P[1:] + P[:1]):
        n = 4
        for i in range(n):
            t = i / n; x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t; direk(b, x, y, 1.35, .11, 'govde')
        for z in (.5, 1.0):
            if y0 == y1 == -3.6: b.tube([(-3.6, -3.6, z), (-1.1, -3.6, z)], .07, 'govde', 6); b.tube([(1.1, -3.6, z), (3.6, -3.6, z)], .07, 'govde', 6)
            else: b.tube([(x0, y0, z), (x1, y1, z)], .07, 'govde', 6)
    b.box((2.4, 2.7, .3), (1.9, .8, .5), 'ahsap', bev=.04); b.box((2.4, 2.7, .52), (1.6, .55, .1), 'mantar', bev=0)
    for i in range(3): b.ico((-2.6 + i * .7, 2.8, .3), .5, 'hasir', 2, .15, sc=(1, .8, .7))
    b.out('sehir_avlu_1')
    b = B()
    for x in (-3.4, 3.4): direk(b, x, 3.4, 3.4, .12); direk(b, x, .6, 2.9, .12)
    b.tube([(-3.6, 3.4, 3.35), (3.6, 3.4, 3.35)], .09, 'govde', 6); b.tube([(-3.6, .6, 2.85), (3.6, .6, 2.85)], .09, 'govde', 6); bez(b, -3.6, 3.6, 3.5, .4, 3.45, 2.9, 'bez_kirmizi')
    for s in (-1, 1): b.box((s * 3.6, 0, .28), (.45, 7.5, .55), 'tas', bev=.05, sub=2, jit=.05)
    b.box((0, 3.6, .28), (7.5, .45, .55), 'tas', bev=.05, sub=2, jit=.05); b.out('sehir_avlu_2')
    b = B()
    for s in (-1, 1): b.box((s * 1.55, -3.6, 1.9), (.85, .9, 3.8), 'sirli', bev=.05, taper=.9); b.box((s * 1.55, -3.6, 3.9), (1.0, 1.05, .25), 'altin', bev=.03); flama(b, s * 3.5, -3.5, 4.4)
    b.box((0, -3.6, 4.25), (4.4, .8, .6), 'sirli', bev=.05); b.box((0, -3.6, 4.62), (4.7, .95, .16), 'altin', bev=.03); boga(b, 0, -4.0, 4.95, 1.1); b.out('sehir_avlu_3')

def halk():   # cüppeli şehirliler (1,75 m)
    def kisi(ad, cup, sac, ek):
        b = B(); b.lathe([(.36, 0), (.3, .5), (.24, 1.0), (.27, 1.3), (.13, 1.45)], cup, n=12, sc=(1, .8, 1)); b.lathe([(.275, 0), (.265, .1)], 'altin', (0, 0, .92), 12, sc=(1, .82, 1))
        for i in range(5): z = .06 + i * .035; b.lathe([(.37 - i * .006, 0), (.365 - i * .006, .02)], 'altin' if i % 2 else cup, (0, 0, z), 12, sc=(1, .8, 1))
        b.lathe([(.07, 1.4), (.07, 1.52)], 'kil', n=8); b.ico((0, 0, 1.63), .145, 'kil', 2, .02, sc=(.9, 1, 1.12), smooth=True); b.ico((0, .035, 1.68), .155, sac, 2, .06, sc=(.95, .95, 1.05), smooth=True)
        ek(b); b.out(ad, aodist=.8)
    def kol(b, m, p):
        for s in (-1, 1): q = p(s); b.tube([(s * .24, 0, 1.33), *q], .065, m, 7); b.ico(q[-1], .06, 'kil', 1, 0, smooth=True)
    def a(b): kol(b, 'bez', lambda s: [(s * .33, -.04, 1.05), (s * .26, -.2, .86)]); b.box((0, -.13, 1.5), (.16, .09, .22), 'koyu', bev=.03)
    def c(b): kol(b, 'bez_kirmizi', lambda s: [(s * .36, 0, 1.5), (s * .16, 0, 1.86)]); jar(b, 0, 0, .5, 1.8)
    def d(b): kol(b, 'bez', lambda s: [(s * .3, -.12, 1.1), (s * .12, -.3, 1.08)]); b.box((0, -.32, 1.14), (.34, .05, .26), 'kil', rot=(-.5, 0, 0), bev=.02)
    kisi('sehir_halk_a', 'bez', 'koyu', a); kisi('sehir_halk_b', 'bez_kirmizi', 'bez', c); kisi('sehir_halk_c', 'sirli', 'bez', d)
JOBS = {'ocak': ocak, 'katip': katip, 'bahce': bahce, 'avlu': avlu, 'halk': halk}
if __name__ == '__main__':
    for k in (sys.argv[1:] or JOBS): JOBS[k]()
