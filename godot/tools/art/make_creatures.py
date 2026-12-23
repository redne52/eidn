#!/usr/bin/env python3
# Edin — Canavarlar, bekçiler ve efsanevi yaratıklar (özgün, kodla heykel). Kullanım: make_creatures.py <id> [--onizle klasör]
# Tripo modeli üretilince assets/models/<id>/<id>.glb üzerine konur (data/models.json ve rig haritası da değişmeli).
import sys, os, math, random, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from creature_lib import *
ALT = (.93, .78, .48); TUN = (.80, .66, .52); LAC = (.12, .22, .55)

# ================================================================ iki ayaklı gövde
def insan_kemik(ayak='insan', kuyruk=0, kanat=False):
    B = {'kok': ((0, .02, .98), (0, .02, 1.1), None), 'bel': ((0, .02, 1.1), (0, .0, 1.36), 'kok'), 'gogus': ((0, 0, 1.36), (0, .02, 1.84), 'bel'), 'boyun': ((0, .02, 1.84), (0, -.04, 2.04), 'gogus'), 'bas': ((0, -.04, 2.04), (0, -.06, 2.42), 'boyun'), 'cene': ((0, -.06, 2.06), (0, -.26, 1.98), 'bas')}
    for s, q in ((1, 'L'), (-1, 'R')):
        B[f'kol{q}_u'] = ((s * .36, .02, 1.74), (s * .56, .04, 1.36), 'gogus'); B[f'kol{q}_o'] = ((s * .56, .04, 1.36), (s * .60, -.22, 1.10), f'kol{q}_u'); B[f'kol{q}_e'] = ((s * .60, -.22, 1.10), (s * .60, -.38, .98), f'kol{q}_o')
        if ayak == 'insan': B[f'bac{q}_u'] = ((s * .16, .02, .98), (s * .22, -.05, .54), 'kok'); B[f'bac{q}_o'] = ((s * .22, -.05, .54), (s * .24, .05, .11), f'bac{q}_u'); B[f'bac{q}_a'] = ((s * .24, .05, .11), (s * .27, -.22, .03), f'bac{q}_o')
        else: B[f'bac{q}_u'] = ((s * .17, .02, .98), (s * .24, -.15, .62), 'kok'); B[f'bac{q}_o'] = ((s * .24, -.15, .62), (s * .25, .17, .33), f'bac{q}_u'); B[f'bac{q}_a'] = ((s * .25, .17, .33), (s * .27, -.10, .04), f'bac{q}_o')
    pt = [(0, .14, 1.04), (0, .34, .98), (0, .50, .80), (0, .60, .58), (0, .70, .42), (0, .86, .38)]
    for i in range(kuyruk): B[f'kuyruk_{i}'] = (pt[i], pt[i + 1], f'kuyruk_{i-1}' if i else 'kok')
    return B
def insan_govde(Y, ten, tex, bacak, btex, ayak='insan', kas=1.0, el=None, karin=None):
    el = el or ten; karin = karin or ten; K = dict(col=ten, tex=tex); G = [('gogus', 1)]
    Y.ell((0, .03, 1.04), (.235, .17, .17), 'kok', col=bacak, tex=btex); Y.ell((0, .02, 1.22), (.205, .145, .2), 'bel', **{**K, 'col': karin})
    Y.ell((0, .03, 1.52), (.30, .185, .27), 'gogus', k=.08, **K); Y.ell((0, .07, 1.72), (.34, .14, .14), 'gogus', k=.08, **K)   # kürek, sırt
    Y.cap((0, .03, 1.8), (0, -.03, 2.04), .135 * kas, .115 * kas, 'boyun', k=.07, **K)
    for i in range(3): Y.iki(lambda s, q: Y.ell((s * .060, -.118 + i * .003, 1.335 - i * .092), (.060, .034, .052), 'bel', k=.03, **{**K, 'col': karin}))        # karın kasları
    def yan(s, q):
        Y.ell((s * .125, -.10, 1.645), (.165 * kas, .078, .115), 'gogus', k=.05, side=(1, -s * .22, .22), **K)                                              # göğüs kası
        Y.ell((s * .17, .02, 1.84), (.17, .085, .075), 'gogus', k=.07, side=(1, 0, -s * .5), **K); Y.ell((s * .21, .10, 1.5), (.13, .08, .22), 'gogus', k=.05, **K)      # trapez, kanat kası
        Y.ell((s * .19, -.03, 1.26), (.055, .11, .15), 'bel', k=.05, **{**K, 'col': karin})
        Y.ell((s * .385, .02, 1.735), (.125 * kas, .125 * kas, .145 * kas), f'kol{q}_u', k=.05, dir=(s * .35, 0, -1), **K)                                         # omuz
        Y.cap((s * .39, .02, 1.70), (s * .56, .04, 1.36), .092 * kas, .072 * kas, f'kol{q}_u', **K); Y.ell((s * .475, -.035, 1.54), (.066 * kas, .06 * kas, .125), f'kol{q}_u', dir=(s * .45, .0, -1), k=.03, **K); Y.ell((s * .49, .085, 1.55), (.066 * kas, .055 * kas, .13), f'kol{q}_u', dir=(s * .45, .05, -1), k=.03, **K)
        Y.cap((s * .56, .04, 1.36), (s * .60, -.22, 1.10), .078 * kas, .048 * kas, f'kol{q}_o', **{**K, 'col': el}); Y.ell((s * .575, -.04, 1.29), (.085 * kas, .075 * kas, .13), f'kol{q}_o', dir=(s * .15, -1, -1), k=.04, **{**K, 'col': el})
        Y.ell((s * .60, -.275, 1.065), (.045, .062, .075), f'kol{q}_e', dir=(0, -1, -.75), k=.03, **{**K, 'col': el})                                             # avuç
        for f in range(4): y = -.30 - f * .016; Y.yol([(s * .625, y, 1.07 - f * .034), (s * .60, y - .055, 1.035 - f * .034), (s * .565, y - .035, 1.02 - f * .034)], [.024, .023, .019], f'kol{q}_e', k=.008, **{**K, 'col': el})
        Y.yol([(s * .57, -.27, 1.09), (s * .545, -.325, 1.085), (s * .565, -.37, 1.06)], [.028, .025, .02], f'kol{q}_e', k=.01, **{**K, 'col': el})
        B = dict(col=bacak, tex=btex); Y.ell((s * .12, .12, 1.0), (.125, .12, .13), 'kok', k=.05, **B)
        if ayak == 'insan':
            Y.cap((s * .15, .02, .96), (s * .22, -.05, .54), .135 * kas, .082, f'bac{q}_u', **B); Y.ell((s * .20, -.075, .76), (.085, .07, .19), f'bac{q}_u', dir=(s * .15, -.1, -1), k=.04, **B)
            Y.cap((s * .22, -.05, .54), (s * .24, .05, .11), .078, .048, f'bac{q}_o', **B); Y.ell((s * .235, .055, .38), (.075, .07, .14), f'bac{q}_o', k=.04, **B); Y.ell((s * .22, -.09, .54), (.055, .045, .06), f'bac{q}_o', k=.03, **B)
            Y.cap((s * .24, .07, .06), (s * .27, -.18, .045), .055, .05, f'bac{q}_a', flat=((0, 0, 1), .85), **B)
            for t in range(4): Y.cap((s * (.225 + t * .032), -.19 + t * .008, .038), (s * (.23 + t * .033), -.245 + t * .015, .03), .024 - t * .002, .02, f'bac{q}_a', k=.008, **B)
        else:
            Y.cap((s * .16, .02, .96), (s * .24, -.15, .62), .15 * kas, .09, f'bac{q}_u', **B); Y.ell((s * .22, -.10, .80), (.10, .09, .20), f'bac{q}_u', dir=(s * .15, -.4, -1), k=.05, **B); Y.ell((s * .19, .07, .84), (.10, .10, .17), f'bac{q}_u', dir=(s * .1, -.3, -1), k=.05, **B)
            alt = {'kartal': dict(col=(.86, .66, .26), tex='pul')}.get(ayak, B); Y.cap((s * .24, -.15, .62), (s * .25, .17, .33), .088, .046, f'bac{q}_o', **B); Y.ell((s * .245, -.05, .55), (.075, .065, .13), f'bac{q}_o', dir=(0, 1, -.9), k=.04, **B)
            Y.cap((s * .25, .17, .33), (s * .265, .02, .08), .046, .042, f'bac{q}_a', **alt)
            if ayak == 'aslan':
                Y.ell((s * .27, -.06, .06), (.09, .13, .058), f'bac{q}_a', k=.03, **B)
                for t in range(4): x = .27 + (t - 1.5) * .046; y = -.17 + abs(t - 1.5) * .02; Y.ell((s * x, y, .045), (.03, .05, .04), f'bac{q}_a', k=.012, **B); Y.pence((s * x, y - .035, .05), (0, -1, -.15), .06, .012, f'bac{q}_a')
            elif ayak == 'kartal':
                Y.ell((s * .265, .0, .06), (.055, .07, .045), f'bac{q}_a', k=.03, **alt)
                for t, a in enumerate((-.6, 0, .6)): d = (math.sin(a) * s, -math.cos(a)); e = (s * .265 + d[0] * .19, d[1] * .19); Y.yol([(s * .265, 0, .06), (s * .265 + d[0] * .1, d[1] * .1, .065), (*e, .035)], [.036, .03, .024], f'bac{q}_a', k=.012, **alt); Y.pence((*e, .04), (*d, 0), .10, .02, f'bac{q}_a', asagi=.7)
                Y.cap((s * .265, .03, .06), (s * .26, .14, .035), .03, .022, f'bac{q}_a', k=.012, **alt); Y.pence((s * .26, .14, .04), (0, 1, 0), .08, .018, f'bac{q}_a', asagi=.8)
            else:
                Y.ell((s * .268, -.01, .10), (.065, .075, .06), f'bac{q}_a', k=.03, **B)
                for t in (-1, 1): Y.tube([(s * .268 + t * .036, .03, .10), (s * .268 + t * .038, -.02, .10), (s * .268 + t * .042, -.10, .004)], [.03, .048, .040], 'boynuz', f'bac{q}_a', (.16, .12, .10), 8)
    Y.iki(yan)
def kuyruk(Y, col, tex, ucol, r=.042, n=5, puskul=.085):
    b = Y.bones
    for i in range(n): a, c, _ = b[f'kuyruk_{i}']; Y.cap(a, c, r * (1.3 - i * .1), r * (1.2 - i * .1), f'kuyruk_{i}', col=col, tex=tex)
    e = b[f'kuyruk_{n-1}'][1]; Y.ell(e, (puskul * .75, puskul * .75, puskul * 1.6), f'kuyruk_{n-1}', dir=(0, 1, -.1), col=ucol, tex='kurk', k=.03); Y.cap(e, V(e) + V((0, .19, -.05)), puskul * .6, .012, f'kuyruk_{n-1}', col=ucol, tex='kurk', k=.02)
def insan_yuz(Y, ten, tex, sakal, sac, y0=-.06, z0=2.2, goz='boynuz', bukle=True, L=.42):
    K = dict(col=ten, tex=tex); c = (0, y0, z0)
    Y.ell((0, y0 + .02, z0 + .03), (.125, .15, .165), 'bas', k=.05, **K); Y.ell((0, y0 - .06, z0 - .07), (.088, .095, .10), 'bas', k=.04, **K)
    Y.cap((-.075, y0 - .118, z0 + .055), (.075, y0 - .118, z0 + .055), .026, .026, 'bas', k=.025, **K); Y.ell((0, y0 - .17, z0 - .01), (.026, .042, .055), 'bas', k=.018, dir=(0, -.35, 1), **K); Y.ell((0, y0 - .185, z0 - .035), (.034, .026, .02), 'bas', k=.012, **K)
    def yan(s, q):
        Y.ell((s * .075, y0 - .09, z0 - .025), (.036, .036, .036), 'bas', k=.03, **K); Y.ell((s * .052, y0 - .148, z0 + .022), (.032, .024, .018), 'bas', op='sub', k=.012); Y.ell((s * .135, y0 + .02, z0 + .0), (.018, .035, .045), 'bas', k=.012, **K)
        Y.goz((s * .050, y0 - .118, z0 + .016), (s * .1, -1, 0), .018, 'bas', goz, (.80, .76, .68)); Y.cap((s * .026, y0 - .142, z0 + .034), (s * .078, y0 - .128, z0 + .030), .011, .010, 'bas', k=.006, col=tuple(x * .8 for x in ten), tex=tex)
        if goz == 'boynuz': Y.goz((s * .051, y0 - .131, z0 + .014), (s * .1, -1, 0), .011, 'bas', goz, (.07, .04, .02))
        Y.cap((s * .02, y0 - .142, z0 + .050), (s * .09, y0 - .118, z0 + .066), .016, .011, 'bas', k=.008, col=sakal, tex='kurk')                                             # kaş
        Y.cap((s * .012, y0 - .178, z0 - .062), (s * .075, y0 - .135, z0 - .085), .018, .013, 'cene', k=.01, col=sakal, tex='kurk')                                         # bıyık
    Y.iki(yan); Y.ell((0, y0 - .152, z0 - .088), (.036, .02, .012), 'cene', k=.01, col=(.52, .26, .20))
    if sakal:   # Asur sakalı: burma bukle sıraları
        t = 'bukle' if bukle else 'kurk'; B = dict(col=sakal, tex=t, bone=[('cene', .7), ('bas', .3)]); Y.ell((0, y0 - .08, z0 - .15), (.115, .085, .085), k=.03, **B); Y.iki(lambda s, q: Y.ell((s * .10, y0 - .03, z0 - .07), (.04, .07, .10), k=.02, **B))
        Y.cap((0, y0 - .10, z0 - .18), (0, y0 - .15, z0 - .14 - L), .105, .07, flat=((0, 1, 0), .62), k=.03, **B)
        for i in range(5): x = (i - 2) * .036; Y.cap((x, y0 - .15, z0 - .16 - L * .8), (x * 1.15, y0 - .165, z0 - .2 - L), .02, .016, k=.01, **{**B, 'bone': 'cene'})
def boynuzlu_tac(Y, z=2.34, y=-.05, r=.15, kat=3, col=ALT):   # tanrısallık tacı: üst üste boynuz çiftleri
    Y.tube([(0, y, z - .02), (0, y, z + .06), (0, y + .01, z + .17), (0, y + .02, z + .25), (0, y + .02, z + .28)], [r, r * .96, r * .78, r * .42, .01], 'altin', 'bas', col, 16)
    Y.halka((0, y, z), (0, 0, 1), r + .002, .045, 'bas', 'tunc', LAC, 18)
    for k in range(kat): Y.iki(lambda s, q: Y.boynuz((s * r * (.95 - k * .16), y - .03, z + .05 + k * .062), (s, -.35, .1), (0, 0, 1), .26 - k * .045, .026 - k * .003, 'bas', ALT, (1, .9, .62), 1.9, 7, 7, 'altin', 0))
def etek(Y, z=1.02, h=.42, r=.235, col=(.75, .62, .42), kat=3, n=22, mat='tuy', ek=.035):   # kaunakes: kat kat yün püskül
    r = r + ek
    for k in range(kat):
        for i in range(n):
            a = (i + k * .5) / n * math.tau; x, y = math.sin(a), -math.cos(a); zz = z - k * h * .27; R = r + .012 + k * .016; f = .85 + .15 * ((i * 7 + k * 3) % 5) / 4; c = tuple(q * f for q in col)
            b = 'kok' if abs(x) < .35 or k == 0 else [('kok', .55), ('bacL_u' if x > 0 else 'bacR_u', .45)]; Y.tuy((x * (R - .03), y * (R - .03) * .84 + .02, zz + .02), (x * (R + .07 + k * .012), y * (R + .07 + k * .02) * .92 + .02, zz - h * .42), .050, (x, y, .2), b, tuple(q * .55 for q in c), c)
def yele(Y, col, col2, n=70, y0=-.04, z0=2.17, L=.2, R0=.15, asagi=.35, bone='bas'):   # aslan yelesi: yontulmuş tutamlar
    R = random.Random(4); Y.ell((0, y0 + .10, z0 + .0), (R0 * 1.12, .13, R0 * 1.25), bone, col=col, tex='kurk', k=.03); Y.ell((0, y0 + .13, z0 - R0 * 1.3), (R0 * 1.1, .11, R0 * 1.1), 'boyun', col=col2, tex='kurk', k=.03)
    for i in range(n):
        a = R.uniform(-1, 1) * math.pi; ring = R.random(); d = np.array([math.sin(a), .25 + ring * 1.1, math.cos(a) * .8]); q = 1 - ring * .45; p = np.array([math.sin(a) * R0 * q, y0 + .02 + ring * .19, z0 + math.cos(a) * (R0 + .02) * q]); l = L * R.uniform(.7, 1.2) * (1.35 if math.cos(a) < -.2 else 1); d = nz(d); p1 = p + d * l * .5; p2 = p1 + nz(d + [0, .25, -asagi - .4]) * l * .55; r = R.uniform(.026, .038)
        Y.yol([p, p1, p2], [r, r * .9, .008], [bone if math.cos(a) > -.3 else 'boyun'] * 2, k=.016, col=col if R.random() < .6 else col2, tex='kurk')
def aslan_bas(Y, kurk, acik, y0=-.06, z0=2.16, yel=((.34, .16, .07), (.46, .25, .10)), bone='bas', dis=True, olc=1.0, kulak=True):
    o = olc; K = dict(col=kurk, tex='kurk', bone=bone); P = lambda x, y, z: (x * o, y0 + y * o, z0 + z * o)
    Y.ell(P(0, .0, .04), (.135 * o, .15 * o, .135 * o), k=.04, **K); Y.cap(P(0, -.08, .03), P(0, -.20, .0), .082 * o, .062 * o, k=.04, **K); Y.cap(P(0, -.10, .075), P(0, -.215, .035), .034 * o, .026 * o, k=.02, **K)
    Y.ell(P(0, -.245, .028), (.036 * o, .02 * o, .022 * o), bone, k=.008, col=(.12, .07, .06))
    Y.cap(P(0, -.06, -.095), P(0, -.185, -.115), .062 * o, .036 * o, 'cene', k=.02, col=acik, tex='kurk'); Y.ell(P(0, -.13, -.055), (.05 * o, .10 * o, .022 * o), 'cene', k=.012, col=(.45, .10, .09))
    def yan(s, q):
        Y.ell(P(s * .042, -.205, -.02), (.044 * o, .045 * o, .034 * o), bone, k=.014, col=acik, tex='kurk'); Y.cap(P(s * .03, -.135, .095), P(s * .10, -.095, .115), .026 * o, .02 * o, bone, k=.018, col=kurk, tex='kurk'); Y.ell(P(s * .085, -.07, -.01), (.05 * o, .06 * o, .055 * o), k=.03, **K)
        Y.ell(P(s * .062, -.142, .066), (.026 * o, .02 * o, .015 * o), bone, op='sub', k=.01); Y.goz(P(s * .062, -.118, .066), (s * .35, -1, 0), .021 * o, bone, 'goz')
        if kulak: Y.ell(P(s * .115, .03, .155), (.042 * o, .022 * o, .05 * o), bone, dir=(s * .4, 0, 1), k=.015, col=kurk, tex='kurk')
        if dis:
            Y.tube([P(s * .036, -.212, -.035), P(s * .038, -.222, -.07), P(s * .036, -.214, -.105)], [.012 * o, .010 * o, .001], 'boynuz', bone, (.93, .90, .80), 6); Y.tube([P(s * .03, -.19, -.09), P(s * .032, -.20, -.06), P(s * .031, -.197, -.035)], [.010 * o, .008 * o, .001], 'boynuz', 'cene', (.93, .90, .80), 6)
            for t in range(3): Y.tube([P(s * (.05 + t * .006), -.18 + t * .032, -.045), P(s * (.05 + t * .006), -.18 + t * .032, -.072)], [.008 * o, .001], 'boynuz', bone, (.93, .90, .80), 5)
    Y.iki(yan)
def kollar_aslan(Y, tip=.075):
    Y.iki(lambda s, q: [Y.pence((s * (.595 - (f == 3) * .01), -.36 - f * .012, 1.03 - f * .034), (-s * .3, -.8, -.55), tip, .014, f'kol{q}_e') for f in range(4)])
def takilar(Y, r=.098, col=ALT, mat='altin'):
    Y.iki(lambda s, q: (Y.halka((s * .455, .03, 1.60), (s * .42, .04, -1), r, .05, f'kol{q}_u', mat, col), Y.halka((s * .592, -.165, 1.155), (s * .1, -1, -1), .064, .10, f'kol{q}_o', mat, col), Y.halka((s * .588, -.14, 1.18), (s * .1, -1, -1), .069, .02, f'kol{q}_o', 'tunc', LAC)))
def degnek(Y, ust, alt=-.85, r=.02, col=(.34, .22, .14), mat='tunc', bone='kolR_e'):   # sağ elde dik asa; döndürdüğü: tepe noktası
    a = (-.60, -.33, alt + .98); b = (-.60, -.33, ust); Y.tube([a, b], r, mat, bone, col, 8); [Y.halka((-.60, -.33, z), (0, 0, 1), r, .05, bone, 'altin', ALT, 10, .008) for z in (ust - .03, ust - .5, a[2] + .06)]; return b

# ================================================================ yaratıklar
def lahmu():
    Y = Yaratik('lahmu', insan_kemik()); ten = (.66, .43, .29); sac = (.10, .065, .05); insan_govde(Y, ten, 'deri', ten, 'deri', kas=1.13); insan_yuz(Y, ten, 'deri', sac, sac, L=.36)
    Y.ell((0, .0, 2.29), (.155, .175, .13), 'bas', col=sac, tex='kurk', k=.02)
    def bukle(s, q):   # altı büyük sarmal bukle: Asur kabartmalarındaki gibi öne bakar
        for j, (x, z, r) in enumerate(((.215, 2.28, .095), (.245, 2.07, .100), (.235, 1.86, .092))):
            y = -.03 - j * .035; b = 'bas' if j < 2 else 'gogus'; Y.cap((s * .10, .06, z + .05), (s * (x - .05), y + .03, z + r * .8), .05, .035, b, col=sac, tex='kurk', k=.02)
            for i in range(44): t = i / 43; a = t * 14.5 + 1.9; rr = r * (1 - t * .86); Y.ell((s * (x + math.cos(a) * rr), y - t * .035, z + math.sin(a) * rr), (.024 - t * .006, .034, .024 - t * .006), b, col=(.20, .13, .09) if i % 2 else sac, tex='kurk', k=.006)
    Y.iki(bukle); Y.ell((0, .10, 2.06), (.15, .09, .24), 'bas', col=sac, tex='kurk', k=.03)
    def dovme(P, N, col, emi):   # kollarda ve göğüste ışıyan nehir dalgaları
        ang = np.arctan2(P[:, 1], np.abs(P[:, 0]) - .47); w = P[:, 2] + .016 * np.sin(ang * 6); kol = (np.abs(P[:, 0]) > .40) & (w > 1.40) & (w < 1.74); g = (np.abs(P[:, 0]) < .30) & (P[:, 1] < -.05) & (np.abs(P[:, 0]) > .07); w2 = P[:, 2] - np.abs(P[:, 0]) * .35 + .012 * np.sin(np.abs(P[:, 0]) * 52); g &= (w2 > 1.50) & (w2 < 1.64)
        for m, ww, ar in ((kol, w, .068), (g, w2, .046)): c = np.clip(1.6 - np.abs((ww / ar) % 1 - .5) * ar / .0065, 0, 1) * m; col[:] = col * (1 - c[:, None]) + np.array([.20, .55, 1.0]) * c[:, None]; emi[:] = np.maximum(emi, c)
    Y.boya.append(dovme); Y.buyut(1.14)
    Y.halka((0, .025, 1.10), (0, 0, 1), (.245, .19), .12, 'kok', 'tunc', TUN, 24, .02); Y.halka((0, .025, 1.10), (0, 0, 1), (.26, .205), .03, 'kok', 'altin', ALT, 24, .02); etek(Y, 1.06, .46, .235, (.72, .60, .38), 3, 24); takilar(Y, .112, TUN, 'tunc')
    # kapı direği: tunç halkalı kütük mızrak
    b = degnek(Y, 2.85, r=.034, col=(.40, .27, .18)); Y.halka((-.60, -.33, 2.86), (0, 1, 0), .13, .05, 'kolR_e', 'altin', ALT, 18, .03); Y.halka((-.60, -.33, 2.60), (1, 0, 0), .06, .04, 'kolR_e', 'tunc', TUN, 12, .02); Y.tube([(-.6, -.33, 2.99), (-.6, -.33, 3.1), (-.6, -.33, 3.32)], [.03, .055, .002], 'tunc', 'kolR_e', TUN, 6)
    return Y, dict(tri=8000, emi_col=(.18, .55, 1.0), rough=.62)
def uridimmu():
    Y = Yaratik('uridimmu', insan_kemik('aslan', 5)); k = (.66, .44, .22); a = (.80, .62, .38); ten = (.62, .42, .28); insan_govde(Y, k, 'kurk', k, 'kurk', 'aslan', 1.05, k, a); insan_yuz(Y, ten, 'deri', (.12, .08, .06), None, L=.44); kuyruk(Y, k, 'kurk', (.22, .12, .07)); kollar_aslan(Y)
    Y.ell((0, .03, 2.22), (.150, .165, .16), 'bas', col=(.12, .08, .06), tex='bukle', k=.02); Y.iki(lambda s, q: Y.ell((s * .12, .06, 2.0), (.075, .085, .12), [('bas', .6), ('gogus', .4)], col=(.12, .08, .06), tex='bukle', k=.02)); boynuzlu_tac(Y, 2.33, -.03, .15); Y.buyut(1.13); yele(Y, (.34, .19, .09), (.48, .29, .13), 60, .02, 1.86, .15, .19, .5, 'gogus')
    Y.halka((0, .025, 1.10), (0, 0, 1), (.232, .178), .09, 'kok', 'tunc', TUN, 22, .018); etek(Y, 1.07, .3, .225, (.55, .16, .11), 2, 22); takilar(Y)
    degnek(Y, 2.5); c = (-.60, -.33, 2.66); pts = [(c[0] + math.sin(t) * .17, c[1], c[2] - math.cos(t) * .17) for t in [-2.35 + i * 4.7 / 14 for i in range(15)]]; Y.tube(pts, [.004 + .034 * math.sin(i / 14 * math.pi) for i in range(15)], 'altin', 'kolR_e', ALT, 8)
    return Y, dict(tri=6000)
def ugallu(id='ugallu_yabani', k=(.60, .42, .24), a=(.78, .62, .42), yel=((.20, .11, .07), (.32, .18, .09)), t=False):
    Y = Yaratik(id, insan_kemik('kartal', 5)); insan_govde(Y, k, 'kurk', (.42, .27, .16), 'tuy', 'kartal', 1.08, k, a); Y.cap((0, .02, 1.95), (0, -.04, 2.12), .14, .13, 'boyun', col=k, tex='kurk'); aslan_bas(Y, k, a, olc=1.18); yele(Y, *yel, 95, -.0, 2.17, .23, .15); kuyruk(Y, k, 'kurk', yel[0]); kollar_aslan(Y)
    Y.iki(lambda s, q: Y.tube([(s * .10, .01, 2.33), (s * .15, .02, 2.52), (s * .16, .05, 2.66)], [.05, .035, .003], 'boynuz', 'bas', k, 7, True, yel[0]))   # uzun dik kulaklar
    Y.halka((0, .025, 1.10), (0, 0, 1), (.235, .18), .08, 'kok', 'tunc', TUN, 22, .018); etek(Y, 1.07, .28, .228, (.16, .24, .48) if not t else (.60, .12, .10), 2, 22); takilar(Y, .104)
    # sol el: hançer, sağ el: topuz
    Y.tube([(-.60, -.33, .72), (-.60, -.33, 1.42)], .021, 'tunc', 'kolR_e', (.34, .22, .14), 8); Y.tube([(-.6, -.33, 1.36), (-.6, -.33, 1.42), (-.6, -.33, 1.50), (-.6, -.33, 1.58), (-.6, -.33, 1.62)], [.03, .085, .10, .075, .02], 'altin' if t else 'tunc', 'kolR_e', ALT if t else TUN, 10)
    for i in range(6): an = i / 6 * math.tau; Y.tube([(-.6 + math.cos(an) * .08, -.33 + math.sin(an) * .08, 1.5), (-.6 + math.cos(an) * .15, -.33 + math.sin(an) * .15, 1.5)], [.024, .002], 'tunc', 'kolR_e', TUN, 5)
    Y.tube([(.60, -.24, 1.07), (.60, -.42, 1.02)], .02, 'tunc', 'kolL_e', (.34, .22, .14), 7); Y.tube([(.60, -.42, 1.02), (.60, -.46, 1.01), (.60, -.66, .955), (.60, -.80, .915)], [.05, .034, .03, .002], 'tunc', 'kolL_e', (.92, .85, .75), 4, False)
    if t: boynuzlu_tac(Y, 2.38, .0, .13, 2)
    return Y, dict(tri=6000)
def kusarikku(id='kusarikku_yabani', k=(.30, .18, .11), t=False):
    Y = Yaratik(id, insan_kemik('boga', 5)); ten = (.58, .38, .25) if not t else (.64, .44, .30); sk = (.09, .06, .05); insan_govde(Y, ten, 'deri', k, 'kurk', 'boga', 1.2); insan_yuz(Y, ten, 'deri', sk, None, L=.34)
    Y.ell((0, .03, 2.25), (.155, .17, .15), 'bas', col=sk, tex='bukle', k=.02); Y.ell((0, .10, 1.98), (.17, .11, .17), [('boyun', .6), ('gogus', .4)], col=sk, tex='bukle', k=.03); Y.ell((0, .08, 1.78), (.27, .13, .12), 'gogus', col=k, tex='kurk', k=.04)   # ense tüyü
    def yan(s, q): Y.boynuz((s * .11, -.02, 2.34), (s * 1, .05, .12), (0, -.35, 1), .52, .062, 'bas', (.86, .78, .62), (.16, .12, .10), 1.75, 10, 10); Y.ell((s * .175, .02, 2.21), (.065, .022, .032), 'bas', col=k, tex='kurk', side=(1, .2, -s * .3), k=.012); Y.ell((s * .33, .05, 1.82), (.15, .12, .07), f'kol{q}_u', col=k, tex='kurk', k=.04, side=(1, 0, -s * .5))
    Y.iki(yan); Y.buyut(1.13); kuyruk(Y, k, 'kurk', sk, .034); Y.halka((0, .025, 1.11), (0, 0, 1), (.25, .195), .13, 'kok', 'altin' if t else 'tunc', ALT if t else TUN, 24, .022); Y.halka((0, .025, 1.11), (0, 0, 1), (.27, .215), .03, 'kok', 'tunc', LAC, 24, .016); takilar(Y, .118, ALT if t else TUN, 'altin' if t else 'tunc')
    for i in range(7): a = -.75 + i * .25; Y.tuy((math.sin(a) * .27, -math.cos(a) * .215 + .02, 1.07), (math.sin(a) * .29, -math.cos(a) * .235 + .02, .74 + abs(a) * .1), .045, (math.sin(a), -math.cos(a), 0), 'kok', (.28, .15, .08), (.50, .30, .16))
    # iki elle taşınan ağır tunç balta
    Y.tube([(-.60, -.33, .55), (-.60, -.33, 1.95)], .026, 'tunc', 'kolR_e', (.34, .22, .14), 8); Z = 1.78
    for sg in (-1, 1): vs = []; [vs.extend([(-.6, -.33 + sg * y, Z + z), (-.6 - .025 * w, -.33 + sg * y, Z + z), (-.6 + .025 * w, -.33 + sg * y, Z + z)]) for y, z, w in ((.02, .09, 1), (.02, -.09, 1), (.20, -.20, .3), (.255, -.10, .1), (.27, 0, .1), (.255, .10, .1), (.20, .20, .3))]; o = [1, 4, 7, 10, 13, 16, 19]; Y.add(vs, [tuple(o), tuple(i + 1 for i in o)[::-1]] + [(o[i], o[(i + 1) % 7], o[(i + 1) % 7] + 1, o[i] + 1)[::-1] for i in range(7)], 'tunc', 'kolR_e', (.9, .78, .6), False)
    return Y, dict(tri=6000, rough=.66)
def girtablullu(id='girtablullu_yabani', kab=(.20, .11, .07), ten=(.52, .32, .20), parlak=(.95, .55, .12), t=False):   # akrep adam
    B = {k: v for k, v in insan_kemik().items() if not k.startswith('bac')}; sh = lambda p: (p[0], p[1] - .34, p[2] + .02); B = {k: (sh(a), sh(b), c) for k, (a, b, c) in B.items()}; B['kok'] = ((0, -.2, .78), (0, -.3, 1.05), None); B['govde'] = ((0, -.1, .72), (0, .45, .66), 'kok')
    kt = [(0, .55, .70), (0, .90, .72), (0, 1.22, .92), (0, 1.40, 1.26), (0, 1.38, 1.64), (0, 1.16, 1.94), (0, .86, 2.06), (0, .60, 1.94)]
    for i in range(7): B[f'kuyruk_{i}'] = (kt[i], kt[i + 1], f'kuyruk_{i-1}' if i else 'govde')
    by = (-.28, -.02, .26, .5)
    for s, q in ((1, 'L'), (-1, 'R')):
        for i, y in enumerate(by): f = (-.5, -.12, .25, .62)[i]; B[f'ay{q}{i}_u'] = ((s * .24, y, .66), (s * .72, y + f * .55, .98), 'govde'); B[f'ay{q}{i}_o'] = ((s * .72, y + f * .55, .98), (s * 1.06, y + f * 1.0, .02), f'ay{q}{i}_u')
        B[f'kis{q}_u'] = ((s * .22, -.42, .66), (s * .50, -.78, .60), 'govde'); B[f'kis{q}_o'] = ((s * .50, -.78, .60), (s * .42, -1.16, .52), f'kis{q}_u')
    Y = Yaratik(id, B); K = dict(col=kab, tex='kabuk'); ac = tuple(min(1, x * 1.9 + .05) for x in kab)
    for i in range(6): t_ = i / 5; Y.ell((0, -.36 + i * .185, .68 - .01 * i), (.32 - .02 * abs(i - 2), .155, .20 - .012 * i), 'govde', k=.012, **K); Y.ell((0, -.30 + i * .185, .80 - .015 * i), (.20, .045, .07), 'govde', k=.02, col=ac, tex='kabuk')
    for i in range(7):
        a, b = np.array(kt[i]), np.array(kt[i + 1]); m = (a + b) / 2; Y.ell(m, (.125 - i * .008, .115 - i * .008, .215), f'kuyruk_{i}', dir=b - a, k=.010, **K); Y.ell(m + np.array([0, .0, 0]) + nz(np.cross(b - a, (1, 0, 0))) * -.08, (.05, .05, .12), f'kuyruk_{i}', dir=b - a, k=.02, col=ac, tex='kabuk')
    Y.ell((0, .52, 1.92), (.125, .17, .125), 'kuyruk_6', dir=(0, -.2, 1), k=.02, col=parlak, tex='kabuk', emi=.45); Y.tube([(0, .42, 1.88), (0, .28, 1.80), (0, .20, 1.62), (0, .20, 1.42)], [.075, .055, .035, .002], 'boynuz', 'kuyruk_6', (.14, .08, .05), 8)
    def yan(s, q):
        for i, y in enumerate(by):
            a, b, _ = B[f'ay{q}{i}_u']; c = B[f'ay{q}{i}_o'][1]; m = tuple((x + z) / 2 for x, z in zip(b, c)); Y.yol([a, b], [.095, .070], f'ay{q}{i}_u', k=.015, **K); Y.ell(b, (.082, .082, .082), f'ay{q}{i}_o', k=.01, col=ac, tex='kabuk'); Y.yol([b, m], [.066, .046], f'ay{q}{i}_o', k=.012, **K); Y.tube([m, tuple((x * .4 + z * .6) for x, z in zip(m, c)), c], [.047, .032, .003], 'boynuz', f'ay{q}{i}_o', (.12, .07, .05), 7)
        a, b, _ = B[f'kis{q}_u']; c = B[f'kis{q}_o'][1]; Y.yol([a, b], [.075, .085], f'kis{q}_u', k=.015, **K); Y.ell((s * .47, -.96, .56), (.155, .24, .125), f'kis{q}_o', dir=(0, 0, 1), k=.02, **K); Y.ell((s * .47, -.90, .64), (.06, .10, .04), f'kis{q}_o', k=.02, col=ac, tex='kabuk')
        Y.tube([(s * .53, -1.08, .56), (s * .58, -1.24, .55), (s * .50, -1.42, .53), (s * .40, -1.50, .52)], [.095, .08, .05, .003], 'boynuz', f'kis{q}_o', (.17, .09, .06), 8); Y.tube([(s * .40, -1.08, .56), (s * .34, -1.22, .55), (s * .36, -1.38, .53)], [.075, .055, .003], 'boynuz', f'kis{q}_o', (.17, .09, .06), 8)
    Y.iki(yan)
    # insan üst gövde (0, -.34) kaydırılmış
    n0 = len(Y.pr); h0 = len(Y.hard); Z = Yaratik.__new__(Yaratik); Z.id = id; Z.bones = B; Z.names = list(B); Z.pr = []; Z.hard = []; B2 = insan_kemik(); Z.bones = B2; insan_govde(Z, ten, 'deri', kab, 'kabuk', kas=1.02); insan_yuz(Z, ten, 'deri', (.08, .05, .04), None, L=.40, goz='goz')
    Z.ell((0, .03, 2.24), (.152, .168, .155), 'bas', col=(.08, .05, .04), tex='bukle', k=.02); Z.ell((0, .12, 2.0), (.13, .08, .17), 'boyun', col=(.08, .05, .04), tex='bukle', k=.03); boynuzlu_tac(Z, 2.32, -.03, .148, 2 + t); Z.buyut(1.13)
    Z.iki(lambda s, q: [Z.ell((s * (.40 + i * .02), .02, 1.80 - i * .055), (.15 - i * .012, .14, .055), f'kol{q}_u', dir=(s * .5, 0, 1), k=.008, **K) for i in range(3)]); Z.ell((0, .10, 1.62), (.24, .12, .2), 'gogus', k=.012, **K); takilar(Z, .096, ALT if t else TUN, 'altin' if t else 'tunc'); Z.halka((0, .02, 1.12), (0, 0, 1), (.225, .17), .09, 'bel', 'tunc', TUN, 20, .02)
    # sağ el: kavisli kılıç (sappara)
    Z.tube([(-.6, -.33, .90), (-.6, -.33, 1.24)], .022, 'tunc', 'kolR_e', (.34, .22, .14), 7); pts = [(-.6, -.33, 1.24), (-.6, -.36, 1.42), (-.6, -.48, 1.60), (-.6, -.52, 1.80), (-.6, -.40, 1.98), (-.6, -.24, 2.08)]; Z.tube(pts, [.026, .028, .04, .046, .036, .003], 'altin' if t else 'tunc', 'kolR_e', (.95, .82, .62), 4, False)
    for q in Z.pr:
        if str(q['bone']).startswith('bac') or (q['bone'] == 'kok'): continue
        for key in ('a', 'b', 'c', 'lo', 'hi'):
            if key in q and key != 'col': q[key] = q[key] + np.array([0, -.34, .02])
        Y.pr.append(q)
    for vs, *r in Z.hard: Y.hard.append(([sh(v) for v in vs], *r))
    Y.cap((0, -.26, .80), (0, -.32, 1.18), .22, .18, 'kok', k=.05, col=kab, tex='kabuk')
    return Y, dict(tri=7500, emi_col=(1, .5, .08), rough=.42, h=.0145)

# ================================================================ dört ayaklılar
def dort_kemik(boyun, kuy, on=(.24, -.42), arka=(.22, .55), z=.95, kanat=None):
    B = {'kok': ((0, arka[1], z), (0, .3, z + .02), None), 'bel': ((0, .3, z + .02), (0, -.05, z + .03), 'kok'), 'gogus': ((0, -.05, z + .03), (0, -.40, z + .08), 'bel')}; p = 'gogus'
    for i in range(len(boyun) - 2): B[f'boyun_{i}'] = (boyun[i], boyun[i + 1], p); p = f'boyun_{i}'
    B['bas'] = (boyun[-2], boyun[-1], p); hb = V(boyun[-2]); ht = V(boyun[-1]); B['cene'] = (tuple(hb + V((0, -.06, -.05))), tuple(ht + V((0, .02, -.14))), 'bas'); p = 'kok'
    for i in range(len(kuy) - 1): B[f'kuyruk_{i}'] = (kuy[i], kuy[i + 1], p); p = f'kuyruk_{i}'
    for s, q in ((1, 'L'), (-1, 'R')):
        x, y = on; B[f'on{q}_u'] = ((s * x * .8, y, z + .02), (s * x * 1.15, y + .12, z * .56), 'gogus'); B[f'on{q}_o'] = ((s * x * 1.15, y + .12, z * .56), (s * x * 1.18, y + .02, .12), f'on{q}_u'); B[f'on{q}_a'] = ((s * x * 1.18, y + .02, .12), (s * x * 1.2, y - .16, .03), f'on{q}_o')
        x, y = arka; B[f'ar{q}_u'] = ((s * x * .8, y, z - .02), (s * x * 1.2, y - .14, z * .58), 'kok'); B[f'ar{q}_o'] = ((s * x * 1.2, y - .14, z * .58), (s * x * 1.2, y + .16, z * .30), f'ar{q}_u'); B[f'ar{q}_a'] = ((s * x * 1.2, y + .16, z * .30), (s * x * 1.22, y - .02, .03), f'ar{q}_o')
        if kanat:
            k = [(s * a, b, c) for a, b, c in kanat]
            for i in range(len(k) - 1): B[f'kanat{q}_{i}'] = (k[i], k[i + 1], f'kanat{q}_{i-1}' if i else 'gogus')
    return B
def dort_govde(Y, col, tex, karin, r=1.0, z=.95, gogus=(.25, .30, .30), on='aslan', arka='aslan', ayakcol=None):
    K = dict(col=col, tex=tex); B = Y.bones; ya = B['kok'][0][1]; yo = B['onL_u'][0][1]
    Y.ell((0, yo + .06, z + .01), gogus, 'gogus', k=.08, flow=(0, 1, 0), **K); Y.ell((0, .08, z + .02), (.215 * r, .34, .235 * r), 'bel', k=.08, flow=(0, 1, 0), **K); Y.ell((0, ya - .03, z), (.215 * r, .25, .235 * r), 'kok', k=.08, flow=(0, 1, 0), **K)
    Y.ell((0, yo - .02, z - .10), (.17 * r, .22, .21 * r), 'gogus', k=.04, col=karin, tex=tex, flow=(0, 1, 0)); Y.ell((0, .06, z - .13), (.14 * r, .34, .12 * r), 'bel', k=.04, col=karin, tex=tex, flow=(0, 1, 0))
    def pati(s, q, p, y, tur, x):
        c = dict(col=ayakcol or col, tex='pul') if tur == 'kartal' else K; b = f'{p}{q}_a'
        if tur == 'aslan':
            Y.ell((s * x, y - .05, .06), (.092 * r, .13, .062), b, k=.03, **K)
            for t in range(4): xx = x + (t - 1.5) * .048 * r; yy = y - .16 + abs(t - 1.5) * .018; Y.ell((s * xx, yy, .048), (.031, .052, .042), b, k=.012, **K); Y.pence((s * xx, yy - .035, .055), (0, -1, -.1), .085, .015, b)
        else:
            Y.ell((s * x, y, .065), (.06, .075, .05), b, k=.03, **c)
            for a in (-.55, 0, .55): d = (math.sin(a) * s, -math.cos(a)); e = (s * x + d[0] * .2, y + d[1] * .2); Y.yol([(s * x, y, .065), (s * x + d[0] * .1, y + d[1] * .1, .075), (*e, .04)], [.04, .034, .026], b, k=.012, **c); Y.pence((*e, .045), (*d, 0), .12, .022, b, asagi=.7)
            Y.cap((s * x, y + .03, .06), (s * x, y + .16, .035), .032, .022, b, k=.012, **c); Y.pence((s * x, y + .16, .04), (0, 1, 0), .09, .018, b, asagi=.8)
    def yan(s, q):
        a, b, _ = B[f'on{q}_u']; c = B[f'on{q}_o'][1]; Y.ell(V(a).lerp(V(b), .22), (.10 * r, .155 * r, .22 * r), f'on{q}_u', dir=V(b) - V(a), k=.06, **K); Y.cap(a, b, .125 * r, .078 * r, f'on{q}_u', k=.05, **K); Y.cap(b, c, .082 * r, .052 * r, f'on{q}_o', k=.04, **K); Y.ell(V(b).lerp(V(c), .28) + V((0, .01, 0)), (.078 * r, .085 * r, .13), f'on{q}_o', dir=V(c) - V(b), k=.04, **K); Y.cap(c, (c[0], c[1] - .03, .08), .052 * r, .05 * r, f'on{q}_a', **K); pati(s, q, 'on', c[1], on, abs(c[0]))
        a, b, _ = B[f'ar{q}_u']; c = B[f'ar{q}_o'][1]; d = B[f'ar{q}_a'][1]; Y.ell(V(a).lerp(V(b), .35), (.115 * r, .185 * r, .25 * r), f'ar{q}_u', dir=V(b) - V(a), k=.06, **K); Y.cap(a, b, .14 * r, .09 * r, f'ar{q}_u', k=.05, **K); Y.cap(b, c, .09 * r, .048 * r, f'ar{q}_o', k=.04, **K); kk = dict(col=ayakcol or col, tex='pul') if arka == 'kartal' else K; Y.cap(c, (d[0], d[1] + .03, .07), .05 * r, .045 * r, f'ar{q}_a', k=.03, **kk); pati(s, q, 'ar', d[1] + .02, arka, abs(d[0]))
    Y.iki(yan)
def zincir(Y, ad, pts, rs, col, tex, k=.05, ek=None, son='bas'):
    n = len(pts) - 1
    for i in range(n): b = f'{ad}_{i}' if f'{ad}_{i}' in Y.bones else son; Y.cap(pts[i], pts[i + 1], rs[i], rs[i + 1], b, k=k, col=col, tex=tex)
def ejder_bas(Y, c, o, col, tex, karin, boy=1.0, dis=8, goz='goz'):   # c: kafa merkezi; burnu -Y
    P = lambda x, y, z: (c[0] + x * o, c[1] + y * o, c[2] + z * o); K = dict(col=col, tex=tex); B = 'bas'; bl = boy
    Y.ell(P(0, .03, .02), (.115 * o, .15 * o, .105 * o), B, k=.04, flow=(0, 1, 0), **K); Y.cap(P(0, -.06, .02), P(0, -.30 * bl, -.012), .082 * o, .05 * o, B, k=.04, flat=((0, 0, 1), .8), **K); Y.cap(P(0, -.04, .075), P(0, -.27 * bl, .03), .03 * o, .024 * o, B, k=.02, **K)
    Y.cap(P(0, .0, -.085), P(0, -.27 * bl, -.125), .062 * o, .032 * o, 'cene', k=.015, flat=((0, 0, 1), .7), col=karin, tex=tex); Y.cap(P(0, -.05, -.06), P(0, -.24 * bl, -.092), .036 * o, .02 * o, 'cene', k=.01, col=(.42, .08, .10))
    def yan(s, q):
        Y.cap(P(s * .035, -.10, .10), P(s * .10, .02, .115), .024 * o, .034 * o, B, k=.02, **K); Y.ell(P(s * .032, -.31 * bl, .012), (.022 * o, .028 * o, .02 * o), B, k=.012, **K); Y.ell(P(s * .082, .03, -.04), (.05 * o, .085 * o, .06 * o), B, k=.03, **K); Y.ell(P(s * .078, -.075, .062), (.025 * o, .028 * o, .016 * o), B, op='sub', k=.01); Y.goz(P(s * .068, -.066, .062), (s, -.7, .1), .023 * o, B, goz)
        for t in range(dis):
            y = -.10 - t * (.19 * bl) / max(1, dis - 1); x = .062 - t * .0045; L = (.055 if t in (1, dis - 2) else .034) * o; Y.tube([P(s * x, y, -.03), tuple(np.array(P(s * x, y - .01, -.03)) - [0, 0, L])], [.010 * o, .001], 'boynuz', B, (.94, .91, .80), 5)
            if t % 2: Y.tube([P(s * (x - .012), y + .012, -.095), tuple(np.array(P(s * (x - .012), y + .01, -.095)) + [0, 0, L * .8])], [.008 * o, .001], 'boynuz', 'cene', (.94, .91, .80), 5)
    Y.iki(yan)
def dikenler(Y, pts, boy, bonef, col=(.30, .20, .14), uc=(.75, .55, .30), mat='boynuz', geri=.6, r=.022):
    for i, (p, L) in enumerate(zip(pts, boy)): Y.tube([(p[0], p[1], p[2] - .03), (p[0], p[1] + L * geri * .3, p[2] + L * .5), (p[0], p[1] + L * geri, p[2] + L)], [r * (1 + L), r * .8, .002], mat, bonef(i, p), col, 6, True, uc)
def egri(pts, n):   # Catmull-Rom ara noktaları
    P = [np.array(p, float) for p in pts]; P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]; out = []
    for i in range(n):
        u = i / (n - 1) * (len(P) - 3); k = min(int(u), len(P) - 4); t = u - k; a, b, c, d = P[k:k + 4]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out
def mushussu():   # kızgın yılan: pullu ince gövde, aslan ön, kartal arka ayak, tek kıvrık boynuz, akrep kuyruğu
    by = [tuple(p) for p in egri([(0, -.42, 1.04), (0, -.66, 1.28), (0, -.72, 1.62), (0, -.80, 1.92), (0, -.98, 2.04)], 7)]; ky = [tuple(p) for p in egri([(0, .62, .97), (0, .95, .90), (0, 1.28, .98), (0, 1.52, 1.26), (0, 1.48, 1.60)], 8)]
    Y = Yaratik('mushussu', dort_kemik(by, ky)); c = (.16, .30, .42); k = (.78, .62, .36); dort_govde(Y, c, 'pul', k, .92, gogus=(.21, .29, .27), on='aslan', arka='kartal', ayakcol=(.86, .62, .22))
    zincir(Y, 'boyun', by, [.17, .135, .115, .105, .10, .10, .09], c, 'pul'); Y.yol([(p[0], p[1] - .055, p[2] - .02) for p in by[:6]], [.12, .10, .085, .075, .07, .065], [f'boyun_{i}' for i in range(5)], k=.03, col=k, tex='pul'); zincir(Y, 'kuyruk', ky, [.15, .12, .095, .08, .068, .058, .05, .04], c, 'pul', son='kuyruk_6')
    ejder_bas(Y, (0, -.98, 2.05), 1.12, c, 'pul', k); Y.boynuz((0, -1.0, 2.16), (0, -.15, 1), (0, 1, .25), .42, .036, 'bas', (.85, .72, .45), (.25, .12, .08), 1.5); Y.iki(lambda s, q: (Y.boynuz((s * .08, -.90, 2.14), (s * .5, .5, .8), (0, 1, .1), .24, .024, 'bas', (.85, .72, .45), (.25, .12, .08), 1.6, 7, 7), Y.tuy((s * .10, -.92, 2.05), (s * .26, -.72, 2.12), .05, (s * .5, 1, .3), 'bas', c, (.80, .20, .10))))
    sp = by[1:6]; bn = [f'boyun_{i}' for i in range(5)]
    for i, p in enumerate(sp): Y.tuy((0, p[1] + .08, p[2] + .02), (0, p[1] + .30, p[2] + .13), .055, (1, 0, 0), bn[i], (.55, .10, .06), (.95, .42, .12))
    dikenler(Y, [(0, -.3 + i * .15, 1.24 - abs(i - 3) * .008) for i in range(7)], [.11] * 7, lambda i, p: 'gogus' if i < 2 else ('bel' if i < 5 else 'kok'), (.55, .12, .07), (.95, .55, .18)); dikenler(Y, [(0, p[1], p[2] + .06) for p in ky[1:5]], [.09, .08, .07, .06], lambda i, p: f'kuyruk_{i+1}', (.55, .12, .07), (.95, .55, .18))
    e = ky[-1]; Y.ell((0, e[1] - .02, e[2] + .06), (.075, .085, .10), 'kuyruk_6', col=(.50, .14, .08), tex='kabuk', k=.02); Y.tube([(0, e[1] - .03, e[2] + .13), (0, e[1] - .09, e[2] + .24), (0, e[1] - .22, e[2] + .27), (0, e[1] - .32, e[2] + .20)], [.05, .038, .022, .002], 'boynuz', 'kuyruk_6', (.18, .09, .06), 8)
    Y.halka((0, -.60, 1.22), (0, -.7, 1), .155, .07, 'boyun_0', 'altin', ALT, 18, .02); Y.halka((0, -.64, 1.28), (0, -.6, 1), .145, .025, 'boyun_1', 'tunc', LAC, 18, .02)
    return Y, dict(tri=7000, rough=.5, h=.0145)
def usumgallu():   # büyük ejder: aslan pençeli, zırh pullu, kor çatlaklı, kanatlı
    by = [tuple(p) for p in egri([(0, -.46, 1.36), (0, -.78, 1.58), (0, -.96, 1.92), (0, -1.10, 2.16), (0, -1.42, 2.24)], 7)]; ky = [tuple(p) for p in egri([(0, .74, 1.18), (0, 1.15, 1.02), (0, 1.62, .72), (0, 2.08, .52), (0, 2.5, .60)], 8)]
    kn = [(.24, -.22, 1.52), (.72, .02, 2.10), (1.28, -.16, 2.46), (2.02, .30, 2.30)]; Y = Yaratik('usumgallu', dort_kemik(by, ky, (.34, -.48), (.32, .68), 1.2, kn)); c = (.25, .15, .15); k = (.62, .30, .16); dort_govde(Y, c, 'pul', k, 1.6, 1.2, (.42, .46, .48)); K = dict(col=c, tex='catlak', cemi=1.0)
    Y.ell((0, -.38, 1.34), (.43, .40, .40), 'gogus', k=.06, **K); Y.ell((0, .08, 1.36), (.36, .56, .31), 'bel', k=.06, **K); Y.iki(lambda s, q: (Y.ell((s * .33, -.42, 1.22), (.17, .26, .32), f'on{q}_u', k=.05, **K), Y.ell((s * .31, .62, 1.10), (.18, .30, .34), f'ar{q}_u', k=.05, **K)))
    zincir(Y, 'boyun', by, [.36, .29, .245, .215, .195, .18, .15], c, 'pul'); Y.yol([(p[0], p[1] - .12, p[2] - .04) for p in by[:6]], [.27, .215, .18, .155, .14, .115], [f'boyun_{i}' for i in range(5)], k=.04, col=k, tex='levha'); zincir(Y, 'kuyruk', ky, [.30, .255, .20, .16, .125, .095, .07, .05], c, 'pul', son='kuyruk_6')
    ejder_bas(Y, (0, -1.38, 2.24), 1.85, c, 'pul', k, 1.05, 9)
    def yan(s, q):
        Y.boynuz((s * .15, -1.28, 2.42), (s * .55, .9, .35), (s * .1, -.3, 1), .78, .068, 'bas', (.36, .28, .22), (.10, .06, .05), 1.35, 9, 11); Y.boynuz((s * .20, -1.24, 2.26), (s * .9, .7, -.1), (0, -.6, .6), .46, .05, 'bas', (.36, .28, .22), (.10, .06, .05), 1.7, 8, 9); Y.boynuz((s * .19, -1.32, 2.12), (s * .8, .7, -.4), (0, -.5, .2), .26, .034, 'bas', (.36, .28, .22), (.10, .06, .05), 1.2, 7, 7); Y.boynuz((s * .07, -1.86, 2.34), (0, .1, 1), (0, 1, 0), .13, .026, 'bas', (.36, .28, .22), (.10, .06, .05), .9, 6, 5)
        p = [np.array([s * a, b, z]) for a, b, z in kn]; bn = [f'kanat{q}_{i}' for i in range(3)]; Y.cap(p[0], p[1], .115, .075, bn[0], col=c, tex='pul'); Y.ell((p[0] * .65 + p[1] * .35), (.10, .11, .24), bn[0], dir=p[1] - p[0], col=c, tex='pul'); Y.cap(p[1], p[2], .075, .05, bn[1], col=c, tex='pul'); Y.tube([p[1], p[1] + [s * .0, -.10, .18], p[1] + [s * .06, -.12, .32]], [.05, .035, .002], 'boynuz', bn[1], (.36, .28, .22), 7); Y.tube([p[2], p[2] + [0, -.14, .16], p[2] + [s * .02, -.24, .20]], [.05, .032, .002], 'boynuz', bn[2], (.36, .28, .22), 7)
        ucl = [np.array(u) * [s, 1, 1] for u in ((2.55, .55, 2.02), (2.35, 1.02, 1.62), (1.85, 1.38, 1.32), (1.20, 1.45, 1.18))]; kok = [np.array([s * .22, .55, 1.42])]
        for j, u in enumerate(ucl): m = p[2] * .5 + u * .5 + np.array([0, 0, .16]); Y.tube([p[2], m, u], [.042, .028, .006], 'boynuz', bn[2] if j < 3 else bn[1], (.16, .11, .11), 7)
        ray = [lambda t, j=j, u=u: (p[2] * (1 - t) ** 2 + (p[2] * .5 + u * .5 + np.array([0, 0, .16])) * 2 * t * (1 - t) * 1.0 + u * t * t) for j, u in enumerate(ucl)] + [lambda t: p[1] * (1 - t) + kok[0] * t]; ka = [bn[2], bn[2], bn[2], bn[1], bn[0]]; G = 6; vs = []; cs = []; bs = []
        for r_i in range(len(ray) - 1):   # zar panelleri: ışınlar arası, kenarı içe kavisli
            U = 4
            for a in range(U + 1):
                w = a / U
                for g in range(G + 1): t = g / G; q0 = ray[r_i](t); q1 = ray[r_i + 1](t); x = q0 * (1 - w) + q1 * w; sag = math.sin(w * math.pi); x = x + (p[2] - x) * (.16 * sag * t * t) + np.array([0, 0, -.10 * sag * math.sin(t * math.pi)]); vs.append(tuple(x)); h_ = .35 + .65 * t; cs.append((.42 * h_ + .10, .12 * h_ + .03, .06 * h_ + .03)); bs.append([(ka[r_i], 1 - w), (ka[r_i + 1], w)] if ka[r_i] != ka[r_i + 1] and 0 < w < 1 else (ka[r_i] if w < 1 else ka[r_i + 1]))
        fs = []; st = (4 + 1) * (G + 1)
        for r_i in range(len(ray) - 1):
            for a in range(4):
                for g in range(G): o = r_i * st + a * (G + 1) + g; fs.append((o, o + 1, o + G + 2, o + G + 1)[::s])
        lut = {v: b for v, b in zip(vs, bs)}; Y.add(vs, fs, 'zar', lambda v: lut[v], cs)
    Y.iki(yan); sr = [tuple(p) for p in egri([(0, -1.05, 2.33), (0, -.86, 2.10), (0, -.62, 1.80), (0, -.3, 1.66), (0, .2, 1.62), (0, .7, 1.48), (0, 1.15, 1.20), (0, 1.62, .86), (0, 2.08, .62)], 19)]; Bn = Y.bones
    def yakin(i, p): return min([b for b in Bn if b[:5] in ('boyun', 'kuyru') or b in ('gogus', 'bel', 'kok')], key=lambda b: ((V(Bn[b][0]) + V(Bn[b][1])) / 2 - V(p)).length)
    dikenler(Y, sr, [.16 + .14 * math.sin(i / 18 * math.pi) for i in range(19)], yakin, (.20, .13, .12), (1.0, .45, .12), r=.032)
    e = ky[-1]; [Y.boynuz((0, e[1] - .06, e[2]), d, (0, 1, .3), .34, .04, 'kuyruk_6', (.36, .28, .22), (.10, .06, .05), .9, 7, 6) for d in ((1, .5, .3), (-1, .5, .3), (0, 1, .7))]
    Y.halka((0, -.70, 1.52), (0, -.8, 1), .325, .10, 'boyun_0', 'altin', ALT, 22, .03); Y.halka((0, -.76, 1.60), (0, -.75, 1), .315, .03, 'boyun_1', 'tunc', LAC, 22, .035)
    return Y, dict(tri=10000, rough=.48, h=.0185, emi_col=(1, .36, .06))
def anzu():   # aslan başlı fırtına kartalı
    kn = [(.20, -.08, 1.52), (.78, .06, 1.92), (1.44, -.14, 1.98), (2.05, .10, 1.86)]; B = {'kok': ((0, .22, 1.08), (0, .10, 1.22), None), 'bel': ((0, .10, 1.22), (0, -.02, 1.42), 'kok'), 'gogus': ((0, -.02, 1.42), (0, -.16, 1.66), 'bel'), 'boyun': ((0, -.16, 1.66), (0, -.26, 1.88), 'gogus'), 'bas': ((0, -.26, 1.88), (0, -.56, 1.98), 'boyun'), 'cene': ((0, -.30, 1.84), (0, -.54, 1.76), 'bas'), 'kuyruk_0': ((0, .30, 1.02), (0, .62, .84), 'kok'), 'kuyruk_1': ((0, .62, .84), (0, 1.15, .62), 'kuyruk_0')}
    for s, q in ((1, 'L'), (-1, 'R')):
        for i in range(3): B[f'kanat{q}_{i}'] = (tuple(np.array(kn[i]) * [s, 1, 1]), tuple(np.array(kn[i + 1]) * [s, 1, 1]), f'kanat{q}_{i-1}' if i else 'gogus')
        B[f'bac{q}_u'] = ((s * .15, .14, 1.06), (s * .22, -.04, .74), 'kok'); B[f'bac{q}_o'] = ((s * .22, -.04, .74), (s * .23, .14, .40), f'bac{q}_u'); B[f'bac{q}_a'] = ((s * .23, .14, .40), (s * .24, -.02, .06), f'bac{q}_o')
    Y = Yaratik('anzu', B); k = (.70, .50, .26); a = (.86, .72, .48); tu = (.26, .20, .24); al = (.86, .60, .20)
    Y.ell((0, -.02, 1.38), (.28, .28, .36), 'gogus', dir=(0, -.45, 1), k=.08, col=tu, tex='tuy', flow=(0, .4, -1)); Y.ell((0, -.20, 1.42), (.22, .17, .28), 'gogus', dir=(0, -.3, 1), k=.04, col=a, tex='tuy', flow=(0, .2, -1)); Y.ell((0, .16, 1.14), (.22, .24, .22), 'kok', k=.08, col=tu, tex='tuy', flow=(0, .8, -.6)); Y.ell((0, .34, 1.0), (.13, .2, .10), 'kuyruk_0', k=.06, col=tu, tex='tuy', dir=(0, 0, 1), flow=(0, 1, -.4)); Y.cap((0, -.12, 1.62), (0, -.26, 1.88), .17, .15, 'boyun', col=k, tex='kurk')
    aslan_bas(Y, k, a, -.34, 1.94, olc=1.35); yele(Y, (.32, .16, .08), (.50, .28, .12), 105, -.24, 1.93, .27, .19, .3)
    def yan(s, q):
        p = [np.array(x) * [s, 1, 1] for x in kn]; bn = [f'kanat{q}_{i}' for i in range(3)]; Y.cap(p[0], p[1], .125, .085, bn[0], col=tu, tex='tuy'); Y.cap(p[1], p[2], .085, .06, bn[1], col=tu, tex='tuy'); Y.cap(p[2], p[3], .055, .025, bn[2], col=tu, tex='tuy')
        def at(t): t *= 3; i = min(2, int(t)); return p[i] * (1 - (t - i)) + p[i + 1] * (t - i), bn[i]
        for kat, (n, l0, l1, w, z, c0, c1, bt) in enumerate(((19, .62, 1.12, .075, -.012, (.20, .15, .18), (.10, .08, .12), (.86, .62, .24)), (15, .42, .62, .07, .018, (.42, .30, .22), (.78, .56, .26), None), (13, .24, .34, .062, .042, (.16, .30, .55), (.26, .50, .80), (.95, .80, .45)))):
            for i in range(n):
                t = .06 + (i / (n - 1)) * (.94 if kat == 0 else .84 - kat * .05); o, b = at(t); f = t ** 1.5; yon = nz([s * (.10 + 1.25 * f ** 1.6), 1 - .72 * f ** 2, -.30 + .12 * f]); L = l0 + (l1 - l0) * math.sin(min(1, t * 1.05) * math.pi * .62); Y.tuy(o + [0, .0, z], o + yon * L + [0, 0, z], w, (0, -.25, 1), b, c0, c1, bt)
        a_, b_, _ = B[f'bac{q}_u']; c_ = B[f'bac{q}_o'][1]; d_ = B[f'bac{q}_a'][1]; Y.cap(a_, b_, .15, .10, f'bac{q}_u', col=tu, tex='tuy'); Y.ell(V(a_).lerp(V(b_), .5), (.12, .15, .2), f'bac{q}_u', dir=V(b_) - V(a_), col=tu, tex='tuy'); Y.cap(b_, V(b_).lerp(V(c_), .55), .09, .06, f'bac{q}_o', col=tu, tex='tuy'); Y.cap(V(b_).lerp(V(c_), .5), c_, .05, .042, f'bac{q}_o', col=al, tex='pul', k=.015); Y.cap(c_, (d_[0], d_[1] + .04, .10), .042, .042, f'bac{q}_a', col=al, tex='pul', k=.015); x = abs(d_[0]); y = d_[1] + .02
        for an in (-.6, 0, .6): d = (math.sin(an) * s, -math.cos(an)); e = (s * x + d[0] * .22, y + d[1] * .22); Y.yol([(s * x, y, .08), (s * x + d[0] * .11, y + d[1] * .11, .09), (*e, .05)], [.045, .038, .03], f'bac{q}_a', k=.012, col=al, tex='pul'); Y.pence((*e, .055), (*d, 0), .15, .027, f'bac{q}_a', asagi=.7)
        Y.cap((s * x, y + .03, .07), (s * x, y + .18, .045), .036, .026, f'bac{q}_a', k=.012, col=al, tex='pul'); Y.pence((s * x, y + .18, .05), (0, 1, 0), .12, .022, f'bac{q}_a', asagi=.8); Y.halka(V(b_).lerp(V(c_), .72), V(c_) - V(b_), .055, .07, f'bac{q}_o', 'altin', ALT, 12, .012)
    Y.iki(yan)
    for i in range(9): an = (i - 4) * .17; Y.tuy((math.sin(an) * .05, .42, .96), (math.sin(an) * .95, .42 + math.cos(an) * .95, .60 - abs(an) * .05), .10, (0, .3, 1), 'kuyruk_1' if i % 2 else 'kuyruk_0', (.26, .20, .24), (.12, .09, .13), (.86, .62, .24))
    for i in range(7): an = (i - 3) * .19; Y.tuy((math.sin(an) * .05, .36, 1.02), (math.sin(an) * .55, .36 + math.cos(an) * .55, .82), .085, (0, .3, 1), 'kuyruk_0', (.42, .30, .22), (.78, .56, .26))
    Y.halka((0, -.20, 1.70), (0, -.45, 1), .20, .07, 'boyun', 'altin', ALT, 20, .02); Y.add([(-.09, -.40, 1.62), (.09, -.40, 1.62), (.09, -.43, 1.42), (-.09, -.43, 1.42), (-.09, -.36, 1.62), (.09, -.36, 1.62), (.09, -.38, 1.42), (-.09, -.38, 1.42)], [(0, 1, 2, 3)[::-1], (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], 'kil_isik', 'gogus', (.25, .62, 1.0), False)   # göğsünde Kader Tableti
    return Y, dict(tri=7000, h=.0145)
YAP = {'lahmu': lahmu, 'uridimmu': uridimmu, 'ugallu_yabani': ugallu, 'kusarikku_yabani': kusarikku, 'girtablullu_yabani': girtablullu, 'mushussu': mushussu, 'usumgallu': usumgallu, 'anzu': anzu,
 # oynanabilir efsaneler: altın taçlı, daha parlak akrabalar
 'ugallu': lambda: ugallu('ugallu', (.80, .60, .30), (.94, .82, .56), ((.55, .22, .06), (.80, .42, .10)), True), 'kusarikku': lambda: kusarikku('kusarikku', (.52, .30, .15), True), 'girtablullu': lambda: girtablullu('girtablullu', (.10, .16, .30), (.60, .40, .26), (.35, .85, 1.0), True)}
if __name__ == '__main__':
    id = sys.argv[1]; t0 = time.time(); Y, o = YAP[id](); Y.uret(**o); print('%.1f sn' % (time.time() - t0))
    if '--onizle' in sys.argv: onizle(None, os.path.join(sys.argv[sys.argv.index('--onizle') + 1], id)); print('önizleme %.1f sn' % (time.time() - t0))
