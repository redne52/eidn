#!/usr/bin/env python3
# Edin — Bütün sesler ve müzik kodla sentezlenir (özgün; örnek/kayıt yok). Çıktı: godot/assets/ses/*.ogg
# Müzik: telli lir (Karplus-Strong), ney, çerçeve davul; makam benzeri dizi. Döngüler dairesel tamponda üretildiği için dikişsizdir.
import os, sys, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, lfilter
SR = 32000; OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'ses')); os.makedirs(OUT, exist_ok=True); rs = np.random.default_rng(7)
T = lambda d: np.arange(int(SR * d)) / SR
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo / SR * 2, min(hi, SR * .49) / SR * 2], 'band', output='sos'), x)
def lp(x, f, o=2): return sosfilt(butter(o, f / SR * 2, output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f / SR * 2, 'high', output='sos'), x)
def env(d, a=.005, p=3.0): t = T(d); return np.minimum(1, t / a) * np.exp(-p * np.maximum(0, t - a) / d * 2)
def ns(d): return rs.normal(0, 1, int(SR * d))
def tone(f, d, p=3.0, a=.004, h=(1, .4, .2)):
    t = T(d); f = np.broadcast_to(f, t.shape); ph = np.cumsum(f) / SR * 2 * np.pi; return sum(k * np.sin(ph * (i + 1)) for i, k in enumerate(h)) * env(d, a, p)
def sweep(a, b, d, c=1.0): return a * (b / a) ** ((T(d) / d) ** c)
def mix(d, *parts):
    o = np.zeros(int(SR * d))
    for at, x, g in parts: i = int(at * SR); n = min(len(x), len(o) - i); o[i:i + n] += x[:n] * g
    return o
def verb(x, d=1.2, g=.25, tail=True, bright=4000):
    ir = lp(ns(d), bright) * np.exp(-T(d) * 5 / d); ir /= np.sqrt((ir ** 2).sum()); n = len(x) + (len(ir) if tail else 0); m = 1 << int(np.ceil(np.log2(n + 1))) if tail else len(x)
    if not tail: ir2 = np.zeros(m); k = min(m, len(ir)); ir2[:k] = ir[:k]; ir = ir2
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[:n]; o = np.zeros(n); o[:len(x)] = x; return o + y * g
def save(n, x, peak=.85, q=.45):
    x = x / (np.abs(x).max() + 1e-9) * peak; x = np.tanh(x * 1.15) / np.tanh(1.15 * peak) * peak if peak > .5 else x
    if n[0] != '~': k = min(400, len(x) // 4); x[-k:] *= np.linspace(1, 0, k)
    with sf.SoundFile(f'{OUT}/{n.strip("~")}.ogg', 'w', SR, 1, format='OGG', subtype='VORBIS', compression_level=1 - q) as f:
        for i in range(0, len(x), 8192): f.write(x[i:i + 8192].astype('float32'))
def swoosh(d, lo, hi, p=2): t = T(d) / d; e = np.sin(np.pi * t ** .7) ** p; a = bp(ns(d), lo, hi); b = bp(ns(d), lo * 2, hi * 1.8); return (a * (1 - t) + b * t * .7) * e
def pluck(f, d=2.0, bright=.5, dec=.996):   # Karplus-Strong tel
    n = int(SR / f); b = lp(rs.uniform(-1, 1, n + 8), 1500 + 6000 * bright, 1)[8:]; x = np.zeros(int(SR * d)); x[:n] = b - b.mean(); a = np.zeros(n + 2); a[0] = 1; a[n] = -dec * .5; a[n + 1] = -dec * .5; return lfilter([1], a, x) * np.minimum(1, (d - T(d)) * 8)
def drum(f=70, d=.6, slap=.3): return tone(sweep(f * 2.1, f, d, .25), d, 4, .002, (1, .2)) + bp(ns(d), 700, 3500) * env(d, .001, 24) * slap
def ney(f, d, vib=5.2): t = T(d); e = np.minimum(1, t / .14) * np.minimum(1, (d - t) / .22); ff = f * (1 + .006 * np.sin(2 * np.pi * vib * t) * np.minimum(1, t / .6)) * (1 - .03 * np.exp(-t * 18)); ph = 2 * np.pi * np.cumsum(ff) / SR; return (np.sin(ph) + .28 * np.sin(2 * ph) + .1 * np.sin(3 * ph) + bp(ns(d), f * .8, f * 4) * .10) * e
sfx = {
 'savur': lambda: swoosh(.26, 500, 2400), 'savur_agir': lambda: mix(.55, (0, swoosh(.5, 180, 1300), 1), (.05, swoosh(.4, 700, 3000), .4)),
 'vurus_normal': lambda: mix(.35, (0, tone(sweep(190, 60, .2), .2, 4), 1), (0, bp(ns(.12), 900, 5000) * env(.12, .001, 5), .8), (.012, bp(ns(.2), 200, 900) * env(.2, .002, 4), .9)),
 'vurus_agir': lambda: verb(mix(.6, (0, tone(sweep(150, 38, .45), .45, 3), 1.5), (0, bp(ns(.2), 500, 4500) * env(.2, .001, 4), .9), (.03, lp(ns(.45), 500) * env(.45, .004, 3), 1.4)), .6, .2),
 'vurus_kritik': lambda: verb(mix(.8, (0, tone(sweep(170, 36, .5), .5, 3), 1.5), (0, hp(ns(.15), 1800) * env(.15, .001, 4), .8), (.0, sum(tone(f, .7, 4, .001, (1,)) for f in (1240, 1873, 2611)) * .3, .7), (.03, lp(ns(.4), 700) * env(.4, .003, 3), 1.2)), .8, .3),
 'vurus_blok': lambda: verb(mix(.6, (0, sum(tone(f, .5, 4, .001, (1,)) for f in (620, 947, 1510, 2230)) * .3, 1), (0, bp(ns(.1), 1500, 7000) * env(.1, .001, 5), .7)), .5, .2),
 'yaralan': lambda: mix(.45, (0, tone(sweep(130, 48, .35), .35, 3), 1.2), (0, bp(ns(.18), 300, 2200) * env(.18, .001, 3), 1), (.04, tone(sweep(330, 210, .3), .3, 2, .03, (1, .7, .5, .35)) , .28)),
 'nefes': lambda: verb(mix(2.0, (0, swoosh(.45, 150, 900) * T(.45) * 2, .5), (.32, (lp(ns(1.6), 900) + .5 * bp(ns(1.6), 900, 4200)) * np.minimum(1, T(1.6) / .08) * np.exp(-T(1.6) * 1.9) * (1 + .4 * lp(ns(1.6), 18) * 6), 1.2), (.32, tone(sweep(95, 55, 1.2), 1.2, 2, .05, (1, .7, .5, .4, .3)), .6)), .9, .25),
 'kacin': lambda: mix(.4, (0, swoosh(.34, 300, 1500), 1), (.02, lp(ns(.12), 300) * env(.12, .004, 3), .6)), 'kanat': lambda: mix(.4, (0, lp(swoosh(.36, 80, 700), 900), 1)),
 'zincir': lambda: verb(mix(.7, (0, pluck(440, .6, .9), .8), (.08, pluck(660, .6, .9), 1)), .7, .3), 'karsi': lambda: verb(mix(.9, *[(i * .045, pluck(f, .8, 1), 1) for i, f in enumerate((523, 659, 784, 1046))]), .8, .35),
 'uyari': lambda: mix(.7, (0, drum(62, .6, .5), 1), (.13, drum(74, .5, .4), .7), (0, bp(ns(.6), 2500, 7000) * env(.6, .1, 2) * (.5 + .5 * np.sign(np.sin(T(.6) * 2 * np.pi * 27))), .22)),
 'ganimet': lambda: verb(mix(1.2, *[(i * .06, tone(f, .8, 4, .002, (1, .25, .1)), .6) for i, f in enumerate((784, 988, 1175, 1568, 1976))]), 1.0, .35), 'al': lambda: verb(mix(.5, (0, pluck(587, .4, 1), 1), (.06, pluck(880, .4, 1), .8)), .4, .2),
 'yenilgi': lambda: verb(mix(2.4, *[(i * .28, pluck(f, 1.8, .4), 1) for i, f in enumerate((294, 277, 220, 147))], (0, tone(sweep(110, 50, 2), 2, 2, .1), .7)), 1.4, .4),
 'ol_yilan': lambda: mix(.95, (0, bp(ns(.9), 2200, 7500) * env(.9, .05, 2) * (1 + .3 * np.sin(T(.9) * 190)), .8), (0, tone(sweep(300, 90, .7), .7, 2, .03, (1, .8, .6, .4)), .45), (.55, lp(ns(.3), 300) * env(.3, .003, 3), 1.3)),
 'ol_kulullu': lambda: mix(1.1, (0, tone(sweep(170, 62, .9, .7) * (1 + .05 * np.sin(T(.9) * 150)), .9, 1.6, .05, (1, .8, .7, .5, .4, .3)), .8), (0, bp(ns(.9), 200, 1100) * env(.9, .06, 2) * (1 + .7 * np.sin(T(.9) * 95)), .5), (.62, lp(ns(.35), 260) * env(.35, .003, 3), 1.8)),
 'oz': lambda: verb(mix(1.6, *[(i * .07, tone(f * (1 + .002 * np.sin(T(1) * 40)), 1.0, 3, .08, (1, .15)), .4) for i, f in enumerate((440, 554, 659, 880, 1109, 1319))], (0, bp(ns(1.3), 1500, 6000) * np.sin(np.pi * T(1.3) / 1.3) ** 2, .10)), 1.4, .5),
 'seviye': lambda: verb(mix(2.6, *[(i * .1, pluck(f, 2.0, .9), 1) for i, f in enumerate((294, 370, 440, 587, 740, 880, 1175))], (.7, drum(55, .9, .4), 1.3), (.7, sum(tone(f, 1.7, 2, .02, (1, .3, .1)) for f in (294, 440, 587, 740)), .3)), 1.6, .4),
 'topla': lambda: mix(.4, *[(i * .07 + .01 * i, bp(ns(.1), 1200, 6000) * env(.1, .012, 3), .6 + .1 * i) for i in range(4)]), 'ye': lambda: mix(.7, *[(i * .2, bp(ns(.13), 500, 3200) * env(.13, .004, 3), 1) for i in range(3)]),
 'pisir': lambda: mix(1.2, (0, hp(ns(1.2), 2600) * env(1.2, .05, 1.5) * (.6 + .8 * (rs.random(int(SR * 1.2)) > .9992).astype(float).cumsum() % 2 * .4), .5), (.1, pluck(440, .8, .8), .5)),
 'sandik': lambda: verb(mix(1.8, (0, bp(np.sign(np.sin(np.cumsum(sweep(38, 75, .6)) / SR * 6.28)) + ns(.6) * .3, 300, 2200) * np.sin(np.pi * T(.6) / .6), .5), (.45, drum(80, .3, .3), .7), *[(.55 + i * .08, pluck(f, 1.2, 1), .8) for i, f in enumerate((440, 554, 659, 880))]), 1.0, .35),
 'tablet': lambda: verb(mix(1.8, (0, lp(ns(.4), 700) * env(.4, .05, 2), .8), (.25, pluck(294, 1.4, .5), 1), (.45, pluck(311, 1.3, .5), .8), (.7, pluck(440, 1.0, .5), .9)), 1.6, .5), 'tik': lambda: mix(.09, (0, tone(sweep(1500, 900, .06), .06, 4, .001, (1, .3)), .6), (0, bp(ns(.03), 2000, 7000) * env(.03, .001, 4), .4)),
 'kesif': lambda: verb(mix(2.6, (0, drum(58, .8, .2), .8), *[(.05 + i * .17, pluck(f, 1.9, .7), 1) for i, f in enumerate((294, 440, 466, 587))], (.5, ney(587, 1.6), .3)), 1.8, .5), 'gorev': lambda: verb(mix(1.8, *[(i * .11, pluck(f, 1.4, .9), 1) for i, f in enumerate((370, 440, 587, 740))]), 1.2, .4),
 'adim_kum': lambda: bp(ns(.16), 350, 2600) * env(.16, .02, 3), 'adim_tas': lambda: mix(.14, (0, bp(ns(.1), 700, 4200) * env(.1, .002, 4), 1), (0, tone(sweep(160, 80, .08), .08, 4), .6)), 'kapi': lambda: verb(mix(2.4, (0, tone(sweep(110, 220, 1.6), 1.6, 1.2, .3, (1, .5, .4, .2)), .5), (0, swoosh(1.7, 300, 2600), .4), (1.1, sum(tone(f, 1.2, 3, .03, (1, .2)) for f in (440, 554, 659)), .4)), 1.6, .5)}
# ---------------------------------------------------------------- dikişsiz döngüler
def loopnoise(d, f):   # daireseldir: süzgeç frekans uzayında
    n = int(SR * d); X = np.fft.rfft(rs.normal(0, 1, n)); fr = np.fft.rfftfreq(n, 1 / SR); return np.fft.irfft(X * f(fr), n)
band = lambda lo, hi: (lambda f: (f / lo) ** 2 / (1 + (f / lo) ** 2) / (1 + (f / hi) ** 4))
def amb():
    d = 24; n = int(SR * d); t = np.arange(n) / SR; sl = lambda k, p: .5 + .5 * np.sin(2 * np.pi * k * t / d + p)
    w = loopnoise(d, band(120, 480)) * (.35 + .65 * sl(3, 0) * sl(2, 1)) + loopnoise(d, band(500, 1100)) * .5 * sl(5, 2) ** 2 * sl(1, .5); w /= np.abs(w).max()
    for k in range(9):   # uzak kuşlar
        at = int(rs.uniform(0, n)); f0 = rs.uniform(2100, 3300)
        for j in range(rs.integers(2, 5)): c = tone(sweep(f0, f0 * rs.uniform(.8, 1.25), .09), .09, 1.5, .02, (1, .1)) * .035; idx = (at + int(j * .15 * SR) + np.arange(len(c))) % n; w[idx] += c
    yield '~ruzgar', w, .5
    r = loopnoise(12, band(350, 2400)) * 1.0; m = int(SR * 12); tt = np.arange(m) / SR; r *= .75 + .25 * np.sin(2 * np.pi * 4 * tt / 12); r /= np.abs(r).max()
    for k in range(150): f = rs.uniform(500, 1500); c = tone(sweep(f, f * 1.6, .06), .06, 2, .01, (1,)) * rs.uniform(.03, .16); idx = (int(rs.uniform(0, m)) + np.arange(len(c))) % m; r[idx] += c
    yield '~nehir', r, .5
    a = loopnoise(8, band(90, 600)) ; m = int(SR * 8); a /= np.abs(a).max() * 1.6
    for k in range(95): c = bp(ns(.03), 1200, 8000) * env(.03, .001, 4) * rs.uniform(.1, .5); idx = (int(rs.uniform(0, m)) + np.arange(len(c))) % m; a[idx] += c
    yield '~ates', a, .5
D0 = 146.83; SC = [0, 1, 4, 5, 7, 8, 10]   # hicaz benzeri dizi (re)
def nt(deg, o=0): return D0 * 2 ** ((SC[deg % 7] + 12 * (deg // 7 + o)) / 12)
class Loop:
    def __init__(s, bars, bpm, beats=4): s.b = 60 / bpm; s.n = int(SR * bars * beats * s.b); s.x = np.zeros(s.n); s.beats = beats
    def add(s, beat, y, g): idx = (int(beat * s.b * SR) + np.arange(len(y))) % s.n; np.add.at(s.x, idx, y * g)
def music():
    L = Loop(24, 72); mel = {}
    R1 = [(0, 0), (1.5, 4), (2, 3), (3, 2), (4, 1), (5.5, 2), (6, 0)]; R2 = [(0, 4), (1, 5), (1.5, 4), (3, 3), (4, 2), (5, 3), (5.5, 2), (6, 1), (7, 0)]
    for bar in range(24):                              # lir eşliği
        ch = [0, 0, 5, 4, 0, 3, 1, 0][bar // 1 % 8]; pat = [0, 4, 7, 9, 7, 4, 2 + 7, 4] if bar % 4 != 3 else [0, 4, 7, 11, 9, 7, 4, 2]
        for i, p in enumerate(pat):
            if (bar in (0, 1, 12) and i % 2) or rs.random() < .08: continue
            L.add(bar * 4 + i * .5 + rs.normal(0, .012), pluck(nt(ch + p, 0), 2.4, .35 + .25 * rs.random(), .9965), .34 * (1 if i % 4 == 0 else .68) * rs.uniform(.85, 1.1))
        if bar % 2 == 0: L.add(bar * 4, pluck(nt(ch, -1), 3.6, .25, .998), .55)
    for start, rf, o in ((4, R1, 1), (6, R2, 1), (8, R1, 1), (10, R2, 0), (15, R2, 1), (17, R1, 1), (20, R1, 0), (22, R2, 0)):   # ney ezgisi
        for i, (b, dg) in enumerate(rf): d = ((rf[i + 1][0] if i + 1 < len(rf) else 8) - b) * L.b; L.add(start * 4 + b, ney(nt(dg, o), d * 1.05), .13)
    t = np.arange(L.n) / SR; dr = sum(np.sin(2 * np.pi * round(f * L.n / SR) / (L.n / SR) * t + p) * g for f, g, p in ((D0 / 2, .5, 0), (D0 * .75, .25, 1), (D0, .16, 2), (D0 * 1.003, .12, 3))); L.x += dr * .10 * (.7 + .3 * np.sin(2 * np.pi * 6 * t / t[-1]))
    for bar in range(8, 24):
        if bar in (12, 13): continue
        for b, f, g in ((0, 62, .34), (1.5, 88, .15), (2.5, 74, .22), (3.5, 96, .12)): L.add(bar * 4 + b, drum(f, .55, .12), g)
    yield '~muzik_kesif', verb(L.x, 2.2, .42, False, 3500), .7
    L = Loop(16, 112)
    for bar in range(16):
        for b, f, g, s in ((0, 52, 1, .3), (.75, 92, .4, .6), (1.5, 56, .8, .3), (2, 100, .45, .8), (2.75, 92, .35, .6), (3, 54, .85, .3), (3.5, 104, .4, .8)): L.add(bar * 4 + b, drum(f, .5, s), g * .62)
        if bar % 4 == 3: [L.add(bar * 4 + 2 + k * .25, drum(70 + k * 6, .4, .5), .32 + .05 * k) for k in range(8)]
        root = [0, 0, 1, 0, 0, 0, 3, 1][bar % 8]
        for k in range(8): L.add(bar * 4 + k * .5, tone(nt(root + (0 if k % 4 else 0) + (4 if k % 8 == 6 else 0), -1), .3, 2.2, .012, (1, .75, .55, .42, .3, .2)), .16); L.add(bar * 4 + k * .5, pluck(nt(root + [0, 4, 7, 4, 8, 7, 4, 2][k], 0), .7, .8, .99), .30)
    for start, seq in ((4, [(0, 7), (1.5, 8), (2, 7), (3, 5), (4, 4), (6, 5), (7, 4)]), (8, [(0, 4), (1, 5), (2, 7), (4, 8), (5, 7), (6, 5), (7, 4)]), (12, [(0, 7), (1.5, 8), (2, 9), (3, 8), (4, 7), (5.5, 5), (6, 4), (7, 2)])):
        for i, (b, dg) in enumerate(seq): L.add(start * 4 + b, ney(nt(dg, 0), ((seq[i + 1][0] if i + 1 < len(seq) else 8) - b) * L.b), .22)
    yield '~muzik_savas', verb(L.x, 1.2, .25, False, 4000), .75
sfx.update({
 'kukreme': lambda: verb(mix(2.2, (0, tone(sweep(70, 105, .35), .35, .5, .08, (1, .8, .7, .5, .4)) , .5), (.18, tone(np.interp(T(1.7), [0, .25, 1.7], [150, 175, 62]) * (1 + .06 * np.sin(2 * np.pi * 27 * T(1.7))), 1.7, 1.8, .06, (1, .9, .8, .7, .55, .4, .3)), 1), (.15, bp(ns(1.8), 180, 1500) * env(1.8, .08, 2) * (.6 + .4 * np.sin(2 * np.pi * 31 * T(1.8))), .8), (.1, tone(sweep(48, 34, 1.7), 1.7, 1.5, .05), .9)), 1.8, .4),
 'ol_buyuk': lambda: verb(mix(3.0, (0, tone(np.interp(T(2.0), [0, .2, 2.0], [170, 190, 40]) * (1 + .08 * np.sin(2 * np.pi * 19 * T(2.0))), 2.0, 1.6, .04, (1, .9, .7, .6, .45, .3)), 1), (0, bp(ns(2.0), 150, 1300) * env(2.0, .05, 2), .7), (1.45, drum(38, 1.2, .5), 1.6), (1.5, lp(ns(1.2), 500) * env(1.2, .005, 3), 1.2)), 2.2, .45),
 'carpma_yer': lambda: verb(mix(1.2, (0, tone(sweep(110, 30, .8), .8, 3), 1.8), (0, lp(ns(.8), 700) * env(.8, .002, 3), 1.4), (.05, bp(ns(.7), 900, 4200) * env(.7, .01, 4) * (rs.random(int(SR * .7)) > .6), .5)), 1.0, .3),
 'patlama': lambda: verb(mix(1.1, (0, swoosh(.5, 300, 2600), .9), (.08, tone(sweep(140, 42, .6), .6, 3), 1.2), (.06, bp(ns(.9), 250, 2600) * env(.9, .02, 2.4), 1)), .9, .3),
 'yildirim': lambda: verb(mix(1.6, (0, hp(ns(.22), 1500) * env(.22, .001, 3), 1.3), (.03, bp(ns(.5), 400, 6000) * env(.5, .001, 4) * (rs.random(int(SR * .5)) > .4), 1), (.05, tone(sweep(90, 32, 1.2), 1.2, 2), 1.3), (.08, lp(ns(1.4), 320) * env(1.4, .02, 2), 1.6)), 1.8, .4),
 'gok_gurultusu': lambda: verb(mix(5.0, *[(.1 + i * .55 + rs.uniform(0, .3), lp(ns(2.2), rs.uniform(90, 240)) * env(2.2, .15, 1.6), rs.uniform(.6, 1.4)) for i in range(5)]), 2.6, .5),
 'cekirdek': lambda: verb(mix(1.8, *[(i * .09, tone(f, 1.2, 2.4, .004, (1, .15, .3)), .7) for i, f in enumerate((587, 740, 880, 1175))], (0, tone(sweep(220, 330, .8), .8, 1.5, .1, (1, .3)), .35)), 1.8, .5),
 'cekirdek_ac': lambda: verb(mix(2.0, *[(i * .085, bp(ns(.06), 900 + i * 160, 5200) * env(.06, .001, 3), .35 + i * .05) for i in range(11)], (0, tone(sweep(110, 440, 1.0) , 1.0, .2, .5, (1, .5, .3, .2)), .45), (.98, hp(ns(.35), 1200) * env(.35, .001, 3), .8), (.98, tone(sweep(150, 45, .6), .6, 3), 1), *[(1.02 + i * .05, pluck(f, .95, 1), .7) for i, f in enumerate((587, 880, 1175))]), 1.6, .4)})
sfx['mistik'] = lambda: verb(mix(3.2, (0, tone(sweep(55, 110, 1.1), 1.1, .3, .7, (1, .6, .4, .3)), .7), (.0, swoosh(1.05, 200, 2600) * T(1.05), .5), (1.0, drum(48, 1.2, .3), 1.6), *[(1.0 + i * .13, pluck(f, 1.9, .9), .9) for i, f in enumerate((294, 440, 554, 740, 880))], (1.05, ney(587, 1.9), .35)), 2.2, .5)
def amb2():
    d = 24; n = int(SR * d); t = np.arange(n) / SR; sl = lambda k, p: .5 + .5 * np.sin(2 * np.pi * k * t / d + p)
    w = loopnoise(d, band(160, 700)) * (.3 + .7 * sl(4, 0) * sl(3, 1)) + loopnoise(d, band(700, 1500)) * .7 * sl(5, 2) ** 3; h = sum(np.sin(2 * np.pi * round(f * d) / d * t + 2.2 * np.sin(2 * np.pi * 3 * t / d + f)) * g for f, g in ((311, .05), (466, .035), (622, .02))) * sl(2, 0) ** 2
    w = w / np.abs(w).max() + h; yield '~ruzgar_bozkir', w, .5
    c = loopnoise(d, band(60, 260)) * (.6 + .4 * sl(2, 1)); c /= np.abs(c).max() * 1.3; c += sum(np.sin(2 * np.pi * round(f * d) / d * t + p) * g for f, g, p in ((55, .16, 0), (82.4, .10, 1), (110.3, .06, 2))) * (.6 + .4 * sl(3, 0))
    for k in range(17):   # damlalar ve kristal çınlaması
        at = int(rs.uniform(0, n)); f = rs.choice([880, 1175, 1318, 1760, 2093]); y = verb(tone(sweep(f * 1.3, f, .5) if k % 3 else f, .5 if k % 3 else 1.6, 5 if k % 3 else 2, .002, (1, .1, .2)), 1.6, .5) * rs.uniform(.03, .09); idx = (at + np.arange(len(y))) % n; c[idx] += y
    yield '~magara', c, .5
def music2():
    L = Loop(16, 92)   # Bozkır: at koşusu davulu, açık beşliler, geniş ney
    for bar in range(16):
        for b, f, g in ((0, 60, .42), (.75, 92, .16), (1, 74, .24), (2, 60, .34), (2.75, 92, .16), (3, 74, .22), (3.5, 98, .14)):
            if bar >= 2: L.add(bar * 4 + b, drum(f, .5, .25), g)
        root = [0, 0, 3, 3, 4, 4, 0, 0][bar % 8]
        for i, p in enumerate([0, 4, 7, 4, 8, 7, 4, 2]): L.add(bar * 4 + i * .5 + rs.normal(0, .01), pluck(nt(root + p, 0), 1.8, .5, .995), .30 * (1 if i % 4 == 0 else .6))
        L.add(bar * 4, pluck(nt(root, -1), 3.0, .3, .998), .5)
    for st, o, seq in ((4, 1, [(0, 4), (2, 7), (3, 5), (4, 4), (5.5, 3), (6, 2)]), (6, 1, [(0, 3), (1.5, 4), (2, 2), (4, 1), (6, 0)]), (10, 1, [(0, 7), (2, 8), (3, 7), (4, 5), (6, 4)]), (12, 1, [(0, 5), (1, 4), (2, 3), (4, 2), (5, 1), (6, 0)])):
        for i, (b, dg) in enumerate(seq): L.add(st * 4 + b, ney(nt(dg, o), ((seq[i + 1][0] if i + 1 < len(seq) else 8) - b) * L.b * 1.04), .15)
    yield '~muzik_bozkir', verb(L.x, 2.0, .38, False, 3600), .7
    L = Loop(16, 60); t = np.arange(L.n) / SR; D = L.n / SR   # Derin Edin: çınlayan cam, ağır dem, seyrek ezgi
    pad = lambda f: np.sin(2 * np.pi * round(f * D) / D * t)
    for i, (f, g) in enumerate(((D0 / 2, .30), (D0 * .75, .16), (D0, .14), (D0 * 1.189, .09), (D0 * 1.5, .08), (D0 * 2.003, .05))): L.x += pad(f) * g * (.55 + .45 * np.sin(2 * np.pi * (i + 1) * t / D + i)) * .55
    for bar in range(16):
        for i, p in enumerate([7, 11, 9, 14] if bar % 2 else [7, 9, 12, 11]):
            if rs.random() < .25: continue
            L.add(bar * 4 + i + rs.normal(0, .02), tone(nt(p, 1), 2.6, 2.6, .004, (1, .05, .22, .02, .08)), .10); L.add(bar * 4 + i + .02, pluck(nt(p, 0), 3.0, .25, .997), .14)
        if bar % 4 == 0: L.add(bar * 4, drum(44, 2.0, .05), .5)
        if bar % 2 == 0: L.add(bar * 4, pluck(nt([0, 5, 3, 1][bar // 2 % 4], -1), 4.5, .2, .9985), .5)
    for st, seq in ((3, [(0, 4), (3, 3), (4, 1), (7, 0)]), (7, [(0, 7), (2, 5), (4, 4)]), (11, [(0, 3), (2, 4), (3, 1), (5, 0)])):
        for i, (b, dg) in enumerate(seq): L.add(st * 4 + b, ney(nt(dg, 0), ((seq[i + 1][0] if i + 1 < len(seq) else 8) - b) * L.b, 4.2), .13)
    yield '~muzik_derin', verb(L.x, 3.4, .6, False, 3000), .65
    L = Loop(16, 126)   # Patron: ağır davullar, alçak yaylı ostinato, yükselen ney çığlığı
    for bar in range(16):
        for b, f, g, s in ((0, 46, 1.1, .3), (.5, 46, .5, .2), (1, 88, .45, .7), (1.5, 52, .8, .3), (2, 100, .6, .9), (2.5, 46, .8, .3), (3, 88, .45, .7), (3.25, 92, .35, .6), (3.5, 104, .5, .8), (3.75, 110, .35, .8)): L.add(bar * 4 + b, drum(f, .5, s), g * .62)
        if bar % 4 == 3: [L.add(bar * 4 + 2 + k * .25, drum(60 + k * 8, .4, .6), .4 + .06 * k) for k in range(8)]
        root = [0, 0, 1, 1, 0, 0, 5, 4][bar % 8]
        for k in range(8): L.add(bar * 4 + k * .5, tone(nt(root + [0, 0, 1, 0, 4, 0, 3, 1][k], -1), .26, 2, .01, (1, .8, .65, .5, .4, .3, .22)), .22)
        if bar % 2 == 0: L.add(bar * 4, tone(nt(root, -2) , 2 * 4 * L.b * .95, 1, .1, (1, .7, .5, .35, .25)), .22)
    for st, seq in ((4, [(0, 7), (1, 8), (2, 11), (4, 9), (5, 8), (6, 7)]), (8, [(0, 11), (2, 9), (3, 8), (4, 7), (6, 8)]), (12, [(0, 7), (.5, 8), (1, 9), (2, 11), (4, 12), (6, 11), (7, 8)])):
        for i, (b, dg) in enumerate(seq): d = ((seq[i + 1][0] if i + 1 < len(seq) else 8) - b) * L.b; L.add(st * 4 + b, ney(nt(dg, 0), d), .22); L.add(st * 4 + b, tone(nt(dg, -1), d, 1, .03, (1, .6, .5, .3)), .10)
    yield '~muzik_patron', verb(L.x, 1.4, .28, False, 4000), .78
only = sys.argv[1:]
for k, f in sfx.items():
    if not only or k in only: save(k, f(), .8)
if not only or 'dongu' in only:
    for g in (amb, music):
        for n, x, p in g(): save(n, x, p, .35)
if not only or 'bolge' in only:
    for g in (amb2, music2):
        for n, x, p in g(): save(n, x, p, .35)
print({f: os.path.getsize(f'{OUT}/{f}') // 1024 for f in sorted(os.listdir(OUT)) if f.endswith('.ogg')})
