#!/usr/bin/env python3
"""Kıyı kuşbakışı harita çizimi: godot/data/kiyi_layout.json -> godot/docs/kiyi_harita.png

Çizim, Godot sahnesinin kullanacağı yerleşim verisinden üretilir; böylece onaylanan
harita ile oyundaki harita aynı kalır. Ayrıca patika ağı üzerinden ilgi noktaları
arası yürüme sürelerini hesaplar (yoğunluk kuralı: 15–20 sn).

Kullanım:  pip install cairocffi   ;   python3 godot/tools/render_map.py
"""
import heapq
import json
import math
import os
import random
import sys

import cairocffi as cairo

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAYOUT = os.path.join(ROOT, "data", "kiyi_layout.json")
RULES = os.path.join(ROOT, "data", "rules.json")
OUT = os.path.join(ROOT, "docs", "kiyi_harita.png")

L = json.load(open(LAYOUT, encoding="utf-8"))
SPEED = float(json.load(open(RULES, encoding="utf-8"))["constants"]["moveSpeed"])

W = 1600
MAP_X, MAP_Y = 50, 150
S = 1500 / L["size"][0]           # piksel / metre
MAP_W = MAP_H = 1500
H = MAP_Y + MAP_H + 470


def hexc(h, a=1.0):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def P(x, z):
    return MAP_X + x * S, MAP_Y + z * S


# ---------------------------------------------------------------- yürüme süreleri
def travel_table():
    pts, adj = [], {}

    def node(p):
        for i, q in enumerate(pts):
            if math.dist(p, q) < 3.0:
                return i
        pts.append(tuple(p)); adj[len(pts) - 1] = []
        return len(pts) - 1

    for path in L["paths"]:
        ids = [node(p) for p in path["points"]]
        for a, b in zip(ids, ids[1:]):
            d = math.dist(pts[a], pts[b])
            adj[a].append((b, d)); adj[b].append((a, d))
    # Patika ortasından geçen düğümleri birbirine bağla (ör. kapı yolu kavşağı)
    for path in L["paths"]:
        for p in path["points"]:
            node(p)

    def dijkstra(src):
        dist = {src: 0.0}; q = [(0.0, src)]
        while q:
            d, u = heapq.heappop(q)
            if d > dist.get(u, 1e9):
                continue
            for v, w in adj[u]:
                nd = d + w
                if nd < dist.get(v, 1e9):
                    dist[v] = nd; heapq.heappush(q, (nd, v))
        return dist

    def snap(p):
        return min(range(len(pts)), key=lambda i: math.dist(pts[i], p))

    poi = {p["id"]: p for p in L["pois"]}
    route = [("kapi_avlusu", "sazlik_koyu"), ("sazlik_koyu", "kamp"), ("kapi_avlusu", "kamp"),
             ("kamp", "kanallar"), ("kanallar", "lamassu_tepesi"), ("kamp", "lamassu_tepesi"),
             ("kamp", "zigurat_etegi"), ("zigurat_etegi", "lahmu_alani"), ("sazlik_koyu", "nehir_magarasi")]
    rows = []
    for a, b in route:
        d = dijkstra(snap(poi[a]["pos"])).get(snap(poi[b]["pos"]))
        rows.append((poi[a]["name"], poi[b]["name"], d, d / SPEED if d else None))
    return rows


# ---------------------------------------------------------------- çizim yardımcıları
def poly(ctx, points, close=False):
    x, y = P(*points[0]); ctx.move_to(x, y)
    for p in points[1:]:
        ctx.line_to(*P(*p))
    if close:
        ctx.close_path()


def smooth(ctx, points):
    """Catmull-Rom ile yumuşak eğri."""
    pp = [points[0]] + list(points) + [points[-1]]
    ctx.move_to(*P(*points[0]))
    for i in range(1, len(pp) - 2):
        p0, p1, p2, p3 = pp[i - 1], pp[i], pp[i + 1], pp[i + 2]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        ctx.curve_to(*P(*c1), *P(*c2), *P(*p2))


def rrect(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    ctx.close_path()


def font(ctx, size, bold=False, serif=False):
    ctx.select_font_face("DejaVu Serif" if serif else "DejaVu Sans", cairo.FONT_SLANT_NORMAL,
                         cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
    ctx.set_font_size(size)


def label(ctx, text, x, y, size=24, bold=True, anchor="c", plate=True, color="#f7ecd4"):
    font(ctx, size, bold)
    ext = ctx.text_extents(text)
    tw, th = ext[4], size
    if anchor == "c":
        lx = x - tw / 2
    elif anchor == "l":
        lx = x
    else:
        lx = x - tw
    if plate:
        ctx.set_source_rgba(*hexc("#1c140e", 0.80))
        rrect(ctx, lx - 10, y - th * 0.82 - 6, tw + 20, th + 14, 8); ctx.fill()
    ctx.set_source_rgba(*hexc(color))
    ctx.move_to(lx, y); ctx.show_text(text)
    return lx, tw


KIND = {
    "guvenli": ("#3fae6e", "Güvenli nokta"),
    "gorev": ("#e2b33b", "Görev noktası"),
    "kaynak": ("#78a83f", "Kaynak alanı"),
    "manzara": ("#4f93cf", "Manzara noktası"),
    "miniboss": ("#dc5a2c", "Mini-boss ini"),
    "gizli": ("#9a72c9", "Gizli alan"),
    "bekci": ("#b8262b", "Bölge bekçisi"),
}


def medallion(ctx, x, y, n, color, r=24):
    ctx.set_source_rgba(0, 0, 0, 0.35); ctx.arc(x + 3, y + 4, r + 4, 0, 2 * math.pi); ctx.fill()
    ctx.set_source_rgba(*hexc("#f7ecd4")); ctx.arc(x, y, r + 4, 0, 2 * math.pi); ctx.fill()
    ctx.set_source_rgba(*hexc(color)); ctx.arc(x, y, r, 0, 2 * math.pi); ctx.fill()
    font(ctx, r * 1.05, True)
    t = str(n); e = ctx.text_extents(t)
    ctx.set_source_rgba(*hexc("#fffaf0"))
    ctx.move_to(x - e[4] / 2, y + r * 0.38); ctx.show_text(t)


# ---------------------------------------------------------------- harita katmanları
def draw_ground(ctx, rnd):
    g = cairo.LinearGradient(MAP_X, MAP_Y, MAP_X + MAP_W, MAP_Y + MAP_H)
    g.add_color_stop_rgba(0, *hexc("#cfa36a")); g.add_color_stop_rgba(0.55, *hexc("#dcb67d"))
    g.add_color_stop_rgba(1, *hexc("#e4c38c"))
    ctx.rectangle(MAP_X, MAP_Y, MAP_W, MAP_H); ctx.set_source(g); ctx.fill()
    for _ in range(900):  # toprak dokusu
        x, z = rnd.uniform(0, 240), rnd.uniform(0, 240)
        ctx.save(); ctx.translate(*P(x, z)); ctx.scale(rnd.uniform(6, 26), rnd.uniform(3, 12))
        ctx.arc(0, 0, 1, 0, 2 * math.pi); ctx.restore()
        ctx.set_source_rgba(*hexc(rnd.choice(["#b98d55", "#e9cc98", "#c79a60"]), rnd.uniform(0.08, 0.2)))
        ctx.fill()
    # su kenarı yeşilliği: kanallar ve nehir boyunca
    for cpath in L["terrain"]["canals"]:
        for (ax, az), (bx, bz) in zip(cpath, cpath[1:]):
            n = int(math.dist((ax, az), (bx, bz)) / 3)
            for i in range(n):
                t = i / max(n, 1)
                x, z = ax + (bx - ax) * t + rnd.uniform(-7, 7), az + (bz - az) * t + rnd.uniform(-7, 7)
                ctx.arc(*P(x, z), rnd.uniform(8, 20), 0, 2 * math.pi)
                ctx.set_source_rgba(*hexc(rnd.choice(["#8f9c46", "#a4ad55", "#7d8a3a"]), 0.22)); ctx.fill()
    riv = L["terrain"]["river"]["points"]
    for (ax, az), (bx, bz) in zip(riv, riv[1:]):
        for i in range(40):
            t = i / 40
            x, z = ax + (bx - ax) * t - rnd.uniform(14, 34), az + (bz - az) * t + rnd.uniform(-6, 6)
            ctx.arc(*P(x, z), rnd.uniform(10, 24), 0, 2 * math.pi)
            ctx.set_source_rgba(*hexc(rnd.choice(["#8f9c46", "#9fa94f"]), 0.2)); ctx.fill()


def draw_edges(ctx, rnd):
    rg = L["terrain"]["ridge"]
    # batı ve kuzey kayalığı
    for side in ("west", "north"):
        ctx.new_path()
        if side == "west":
            ctx.move_to(*P(-1, -1))
            for z in range(0, 245, 6):
                ctx.line_to(*P(rg["west"] + rnd.uniform(-4, 5), z))
            ctx.line_to(*P(-1, 241))
        else:
            ctx.move_to(*P(-1, -1))
            for x in range(0, 200, 6):
                ctx.line_to(*P(x, rg["north"] + rnd.uniform(-4, 5)))
            ctx.line_to(*P(200, -1))
        ctx.close_path()
        ctx.set_source_rgba(*hexc("#7b5a3b")); ctx.fill_preserve()
        ctx.set_source_rgba(*hexc("#4a3424")); ctx.set_line_width(3); ctx.stroke()
    for _ in range(140):  # kaya parçaları
        if rnd.random() < 0.5:
            x, z = rnd.uniform(0, rg["west"]), rnd.uniform(0, 240)
        else:
            x, z = rnd.uniform(0, 200), rnd.uniform(0, rg["north"])
        ctx.arc(*P(x, z), rnd.uniform(5, 14), 0, 2 * math.pi)
        ctx.set_source_rgba(*hexc(rnd.choice(["#5b412b", "#94704a", "#6a4c32"]), 0.8)); ctx.fill()
    # güney kum tepeleri
    for i in range(9):
        x = 10 + i * 24 + rnd.uniform(-5, 5)
        ctx.save(); ctx.translate(*P(x, 240)); ctx.scale(80, 34); ctx.arc(0, 0, 1, math.pi, 2 * math.pi); ctx.restore()
        ctx.set_source_rgba(*hexc("#ecd09c", 0.85)); ctx.fill()


def draw_hill(ctx):
    for h in L["terrain"]["hills"]:
        cx, cz = h["center"]
        for i, r in enumerate([1.0, 0.78, 0.56, 0.34]):
            ctx.save(); ctx.translate(*P(cx, cz)); ctx.scale(h["radius"] * S * r, h["radius"] * S * r * 0.82)
            ctx.arc(0, 0, 1, 0, 2 * math.pi); ctx.restore()
            ctx.set_source_rgba(*hexc(["#c49660", "#b78a55", "#aa7e4c", "#9c7244"][i], 0.9)); ctx.fill_preserve()
            ctx.set_source_rgba(*hexc("#7e5a36", 0.6)); ctx.set_line_width(2); ctx.stroke()


def draw_water(ctx, rnd):
    # kanallar
    for c in L["terrain"]["canals"]:
        poly(ctx, c); ctx.set_source_rgba(*hexc("#a58654")); ctx.set_line_width(4.2 * S)
        ctx.set_line_cap(cairo.LINE_CAP_ROUND); ctx.set_line_join(cairo.LINE_JOIN_ROUND); ctx.stroke()
        poly(ctx, c); ctx.set_source_rgba(*hexc("#3c84a2")); ctx.set_line_width(2.4 * S); ctx.stroke()
        poly(ctx, c); ctx.set_source_rgba(*hexc("#8cc8da", 0.6)); ctx.set_line_width(0.6 * S); ctx.stroke()
    # nehir
    rv = L["terrain"]["river"]; w = rv["width"]
    for width, col in [(w + 10, "#b39363"), (w + 4, "#8f7a4f"), (w, "#2b6784"), (w * 0.62, "#357a98"), (w * 0.25, "#4b93b0")]:
        smooth(ctx, rv["points"]); ctx.set_source_rgba(*hexc(col)); ctx.set_line_width(width * S)
        ctx.set_line_cap(cairo.LINE_CAP_BUTT); ctx.stroke()
    for _ in range(70):  # dalga çizgileri
        t = rnd.random(); pts = rv["points"]; seg = min(int(t * (len(pts) - 1)), len(pts) - 2)
        u = t * (len(pts) - 1) - seg
        x = pts[seg][0] + (pts[seg + 1][0] - pts[seg][0]) * u + rnd.uniform(-8, 8)
        z = pts[seg][1] + (pts[seg + 1][1] - pts[seg][1]) * u
        ctx.move_to(*P(x - 3, z)); ctx.curve_to(*P(x - 1, z - 1.2), *P(x + 1, z - 1.2), *P(x + 3, z))
        ctx.set_source_rgba(*hexc("#bfe3ee", 0.55)); ctx.set_line_width(2); ctx.stroke()


def draw_reeds(ctx, rnd):
    for pg in L["terrain"]["reeds"]:
        poly(ctx, pg, close=True); ctx.set_source_rgba(*hexc("#77803a", 0.45)); ctx.fill()
        xs = [p[0] for p in pg]; zs = [p[1] for p in pg]
        # çokgen içine sazlık çizgileri
        ctx.save(); poly(ctx, pg, close=True); ctx.clip()
        for _ in range(1600):
            x, z = rnd.uniform(min(xs), max(xs)), rnd.uniform(min(zs), max(zs))
            bx, by = P(x, z); hgt = rnd.uniform(8, 18); lean = rnd.uniform(-4, 4)
            ctx.move_to(bx, by); ctx.line_to(bx + lean, by - hgt)
            ctx.set_source_rgba(*hexc(rnd.choice(["#4f5a22", "#66702c", "#8a8f3e"]), 0.85))
            ctx.set_line_width(1.6); ctx.stroke()
            if rnd.random() < 0.18:
                ctx.save(); ctx.translate(bx + lean, by - hgt); ctx.scale(1.6, 4)
                ctx.arc(0, 0, 1, 0, 2 * math.pi); ctx.restore()
                ctx.set_source_rgba(*hexc("#7a5130", 0.9)); ctx.fill()
        ctx.restore()


def draw_orchard(ctx, rnd):
    o = L["terrain"]["orchard"]; cx, cz = o["center"]
    for _ in range(14):
        a, r = rnd.uniform(0, 2 * math.pi), rnd.uniform(0, o["radius"])
        x, y = P(cx + math.cos(a) * r, cz + math.sin(a) * r)
        ctx.set_source_rgba(0, 0, 0, 0.25); ctx.arc(x + 5, y + 5, 15, 0, 2 * math.pi); ctx.fill()
        for k in range(7):  # hurma yaprağı yıldızı
            ang = k / 7 * 2 * math.pi + rnd.uniform(-0.2, 0.2)
            ctx.move_to(x, y); ctx.line_to(x + math.cos(ang) * 17, y + math.sin(ang) * 17)
            ctx.set_source_rgba(*hexc(rnd.choice(["#4f7a2c", "#5f8d34", "#3f6624"]))); ctx.set_line_width(5)
            ctx.set_line_cap(cairo.LINE_CAP_ROUND); ctx.stroke()
        ctx.set_source_rgba(*hexc("#6a4a2a")); ctx.arc(x, y, 3.5, 0, 2 * math.pi); ctx.fill()


def draw_paths(ctx):
    style = {"ana": (3.6, "#f4e3bc", "#a8875a", None), "yan": (2.2, "#efdcb1", "#a8875a", [14, 9]),
             "gizli": (1.2, "#fbf1d8", None, [3, 9])}
    for path in L["paths"]:
        w, col, edge, dash = style[path["kind"]]
        ctx.set_line_cap(cairo.LINE_CAP_ROUND); ctx.set_line_join(cairo.LINE_JOIN_ROUND)
        if edge:
            smooth(ctx, path["points"]); ctx.set_dash([]); ctx.set_source_rgba(*hexc(edge, 0.8))
            ctx.set_line_width(w * S + 4); ctx.stroke()
        smooth(ctx, path["points"]); ctx.set_dash(dash or [])
        ctx.set_source_rgba(*hexc(col)); ctx.set_line_width(w * S if path["kind"] != "gizli" else 4)
        ctx.stroke()
    ctx.set_dash([])


def draw_ziggurat(ctx, lm):
    cx, cz = lm["pos"]; size = lm["size"]
    x0, y0 = P(cx - size / 2, cz - size / 2); s = size * S
    ctx.set_source_rgba(0, 0, 0, 0.32); ctx.rectangle(x0 + 26, y0 + 30, s, s); ctx.fill()
    tiers = [("#a8693c", 0.0), ("#bd7b48", 0.16), ("#d08f58", 0.31), ("#e0a56b", 0.44)]
    for col, f in tiers:
        ctx.set_source_rgba(*hexc(col)); ctx.rectangle(x0 + s * f, y0 + s * f, s * (1 - 2 * f), s * (1 - 2 * f))
        ctx.fill_preserve(); ctx.set_source_rgba(*hexc("#5e3a1f", 0.7)); ctx.set_line_width(2.5); ctx.stroke()
    # güneye inen merdiven
    ctx.set_source_rgba(*hexc("#f0c38a")); ctx.rectangle(x0 + s * 0.44, y0 + s * 0.44, s * 0.12, s * 0.56); ctx.fill()
    for i in range(14):
        yy = y0 + s * 0.46 + i * s * 0.038
        ctx.move_to(x0 + s * 0.44, yy); ctx.line_to(x0 + s * 0.56, yy)
        ctx.set_source_rgba(*hexc("#9b6436", 0.7)); ctx.set_line_width(1.5); ctx.stroke()
    ctx.set_source_rgba(*hexc("#7a3f22")); ctx.rectangle(x0 + s * 0.45, y0 + s * 0.45, s * 0.1, s * 0.1); ctx.fill()


def draw_lamassu(ctx, lm):
    x, y = P(*lm["pos"])
    ctx.set_source_rgba(0, 0, 0, 0.3); ctx.rectangle(x - 22 + 8, y - 14 + 10, 44, 28); ctx.fill()
    ctx.set_source_rgba(*hexc("#d9c7a3")); ctx.rectangle(x - 22, y - 14, 44, 28); ctx.fill_preserve()
    ctx.set_source_rgba(*hexc("#6d5a3e")); ctx.set_line_width(2); ctx.stroke()
    # kanat (kırık)
    ctx.move_to(x - 18, y - 12); ctx.line_to(x + 8, y - 34); ctx.line_to(x + 18, y - 26); ctx.line_to(x + 4, y - 12)
    ctx.close_path(); ctx.set_source_rgba(*hexc("#c8b48c")); ctx.fill_preserve()
    ctx.set_source_rgba(*hexc("#6d5a3e")); ctx.stroke()
    for i in range(3):
        ctx.move_to(x - 10 + i * 7, y - 16 - i * 4); ctx.line_to(x + 2 + i * 6, y - 26 - i * 2); ctx.stroke()
    ctx.move_to(x + 12, y + 4); ctx.line_to(x + 22, y + 14); ctx.set_line_width(3); ctx.stroke()  # kırık parça
    ctx.set_source_rgba(*hexc("#b9a47c")); ctx.rectangle(x + 20, y + 10, 10, 7); ctx.fill()


def draw_gate(ctx, lm):
    x, y = P(*lm["pos"])
    g = cairo.RadialGradient(x, y - 10, 4, x, y - 10, 70)
    g.add_color_stop_rgba(0, *hexc("#8ff0ff", 0.75)); g.add_color_stop_rgba(1, *hexc("#8ff0ff", 0))
    ctx.set_source(g); ctx.arc(x, y - 10, 70, 0, 2 * math.pi); ctx.fill()
    ctx.set_source_rgba(*hexc("#5d4a3a")); ctx.set_line_width(12)
    ctx.move_to(x - 26, y + 12); ctx.line_to(x - 26, y - 12); ctx.arc(x, y - 12, 26, math.pi, 2 * math.pi)
    ctx.line_to(x + 26, y + 12); ctx.stroke()
    ctx.set_source_rgba(*hexc("#c6fbff")); ctx.set_line_width(4)
    ctx.arc(x, y - 12, 17, math.pi, 2 * math.pi); ctx.stroke()


def draw_huts(ctx, rnd):
    cx, cz = [p for p in L["pois"] if p["id"] == "sazlik_koyu"][0]["pos"]
    for dx, dz, w, h in [(-20, 4, 9, 7), (-6, 14, 8, 7), (10, 12, 10, 7)]:
        x0, y0 = P(cx + dx - w / 2, cz + dz - h / 2)
        ctx.set_source_rgba(0, 0, 0, 0.28); ctx.rectangle(x0 + 6, y0 + 8, w * S, h * S); ctx.fill()
        ctx.set_source_rgba(*hexc("#c08a58")); ctx.rectangle(x0, y0, w * S, h * S); ctx.fill()
        ctx.set_source_rgba(*hexc("#7b5130")); ctx.set_line_width(3); ctx.rectangle(x0, y0, w * S, h * S)
        ctx.stroke()
        ctx.set_source_rgba(*hexc("#a8774a")); ctx.rectangle(x0 + w * S * 0.55, y0 + h * S * 0.2, w * S * 0.4, h * S * 0.45)
        ctx.fill()  # çökmüş köşe
    # kapı avlusu yapıları: demirci, tüccar, kâhin, kiler
    gx, gz = [p for p in L["pois"] if p["id"] == "kapi_avlusu"][0]["pos"]
    ctx.set_source_rgba(*hexc("#e8d2a6", 0.7)); ctx.arc(*P(gx, gz - 4), 15 * S, 0, 2 * math.pi); ctx.fill()
    for dx, dz in [(-19, -8), (19, -8), (-19, 6), (19, 6)]:
        x0, y0 = P(gx + dx - 3.5, gz + dz - 3)
        ctx.set_source_rgba(*hexc("#b98252")); ctx.rectangle(x0, y0, 7 * S, 6 * S); ctx.fill_preserve()
        ctx.set_source_rgba(*hexc("#6e4628")); ctx.set_line_width(2.5); ctx.stroke()


def draw_campfire(ctx, x, y):
    g = cairo.RadialGradient(x, y, 2, x, y, 46)
    g.add_color_stop_rgba(0, *hexc("#ffcc66", 0.9)); g.add_color_stop_rgba(1, *hexc("#ff7a1a", 0))
    ctx.set_source(g); ctx.arc(x, y, 46, 0, 2 * math.pi); ctx.fill()
    for a in range(0, 360, 45):
        r = math.radians(a)
        ctx.set_source_rgba(*hexc("#6b6058")); ctx.arc(x + math.cos(r) * 13, y + math.sin(r) * 13, 4, 0, 2 * math.pi)
        ctx.fill()


def danger(ctx, x, y, r, col):
    g = cairo.RadialGradient(x, y, r * 0.3, x, y, r)
    g.add_color_stop_rgba(0, *hexc(col, 0.0)); g.add_color_stop_rgba(0.7, *hexc(col, 0.18))
    g.add_color_stop_rgba(1, *hexc(col, 0.42))
    ctx.set_source(g); ctx.arc(x, y, r, 0, 2 * math.pi); ctx.fill()
    ctx.set_source_rgba(*hexc(col, 0.85)); ctx.set_line_width(3); ctx.set_dash([10, 7])
    ctx.arc(x, y, r, 0, 2 * math.pi); ctx.stroke(); ctx.set_dash([])


def draw_minor(ctx, m):
    x, y = P(*m["pos"])
    k = m["kind"]
    if k == "canavar":
        for i in range(m.get("count", 1)):
            a = i / max(m["count"], 1) * 2 * math.pi
            px, py = x + math.cos(a) * 14, y + math.sin(a) * 14
            ctx.set_source_rgba(*hexc("#2a0f0b")); ctx.arc(px, py, 9, 0, 2 * math.pi); ctx.fill()
            ctx.set_source_rgba(*hexc("#e0412f" if m["type"] == "basmu" else "#f08a24"))
            ctx.arc(px, py, 7, 0, 2 * math.pi); ctx.fill()
        name = {"basmu": "Başmu", "uridimmu": "Uridimmu"}[m["type"]]
        label(ctx, name, x, y + 42, size=17, bold=False)
    elif k == "kaynak":
        col = {"ot": "#4f9a36", "meyve": "#d9862b", "ruh_mantari": "#8fe0d0"}[m["type"]]
        ctx.set_source_rgba(*hexc("#1c140e", 0.85)); ctx.arc(x, y, 13, 0, 2 * math.pi); ctx.fill()
        ctx.set_source_rgba(*hexc(col))
        for a in range(0, 360, 72):
            r = math.radians(a); ctx.arc(x + math.cos(r) * 5, y + math.sin(r) * 5, 4, 0, 2 * math.pi); ctx.fill()
    elif k == "sandik":
        ctx.set_source_rgba(0, 0, 0, 0.3); ctx.rectangle(x - 12 + 4, y - 9 + 5, 24, 18); ctx.fill()
        ctx.set_source_rgba(*hexc("#8a5a2b")); ctx.rectangle(x - 12, y - 9, 24, 18); ctx.fill()
        ctx.set_source_rgba(*hexc("#f0c040")); ctx.set_line_width(3); ctx.rectangle(x - 12, y - 9, 24, 18); ctx.stroke()
        ctx.move_to(x - 12, y - 2); ctx.line_to(x + 12, y - 2); ctx.stroke()
        if m["type"] == "muhurlu":
            label(ctx, "Mühürlü sandık", x + 22, y + 7, size=17, bold=False, anchor="l")
    elif k == "sunak":
        ctx.set_source_rgba(*hexc("#e9dcc0")); ctx.rectangle(x - 10, y - 10, 20, 20); ctx.fill_preserve()
        ctx.set_source_rgba(*hexc("#3fae6e")); ctx.set_line_width(4); ctx.stroke()
        label(ctx, "Küçük sunak", x, y + 36, size=17, bold=False)
    elif k == "gecit":
        ctx.set_source_rgba(*hexc("#3a2a1c")); ctx.set_line_width(7)
        for dx in (-14, 14):
            ctx.move_to(x + dx, y - 14); ctx.line_to(x + dx, y + 16); ctx.stroke()
        ctx.move_to(x - 18, y - 14); ctx.line_to(x + 18, y - 14); ctx.stroke()
        ctx.set_source_rgba(*hexc("#b8262b")); ctx.set_line_width(4)
        ctx.move_to(x - 8, y - 4); ctx.line_to(x + 8, y + 10); ctx.move_to(x + 8, y - 4); ctx.line_to(x - 8, y + 10)
        ctx.stroke()
        label(ctx, "Bozkır geçidi (kapalı)", x - 26, y + 6, size=17, bold=False, anchor="r")


def tablet_icon(ctx, x, y):
    ctx.set_source_rgba(0, 0, 0, 0.35); rrect(ctx, x - 9 + 3, y - 12 + 4, 18, 24, 4); ctx.fill()
    ctx.set_source_rgba(*hexc("#e9cf96")); rrect(ctx, x - 9, y - 12, 18, 24, 4); ctx.fill_preserve()
    ctx.set_source_rgba(*hexc("#7a5a30")); ctx.set_line_width(2); ctx.stroke()
    for i in range(3):
        ctx.move_to(x - 5, y - 6 + i * 6); ctx.line_to(x + 5, y - 6 + i * 6); ctx.stroke()


# ---------------------------------------------------------------- ana çizim
def main():
    rnd = random.Random(7)
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    ctx = cairo.Context(surf)
    ctx.set_source_rgba(*hexc("#20160f")); ctx.paint()

    ctx.save(); ctx.rectangle(MAP_X, MAP_Y, MAP_W, MAP_H); ctx.clip()
    draw_ground(ctx, rnd); draw_hill(ctx); draw_edges(ctx, rnd); draw_water(ctx, rnd); draw_reeds(ctx, rnd)
    draw_orchard(ctx, rnd); draw_paths(ctx); draw_huts(ctx, rnd)
    lm = {l["id"]: l for l in L["landmarks"]}
    draw_ziggurat(ctx, lm["zigurat"]); draw_lamassu(ctx, lm["lamassu"]); draw_gate(ctx, lm["ruh_kapisi"])
    pois = {p["id"]: p for p in L["pois"]}
    draw_campfire(ctx, *P(*pois["kamp"]["pos"]))
    danger(ctx, *P(*pois["zigurat_etegi"]["pos"]), 15 * S, "#dc5a2c")
    danger(ctx, *P(*pois["lahmu_alani"]["pos"]), 19 * S, "#b8262b")
    for m in L["minor"]:
        draw_minor(ctx, m)
    # bekçi alanı: sancaklar ve kemikler
    lx, ly = P(*pois["lahmu_alani"]["pos"])
    for a in range(0, 360, 60):
        r = math.radians(a); px, py = lx + math.cos(r) * 19 * S, ly + math.sin(r) * 19 * S
        ctx.set_source_rgba(*hexc("#3a2a1c")); ctx.set_line_width(4); ctx.move_to(px, py); ctx.line_to(px, py - 30)
        ctx.stroke()
        ctx.set_source_rgba(*hexc("#b8262b")); ctx.move_to(px, py - 30); ctx.line_to(px + 18, py - 24)
        ctx.line_to(px, py - 18); ctx.fill()
    ctx.restore()

    # yer adları (simge yapılar)
    label(ctx, "ZİGURAT", *P(108, 6), size=22, plate=True, color="#ffe2b0")
    label(ctx, "FIRAT", *P(222, 60), size=22, color="#cfefff")
    label(ctx, "Hurmalık", *P(158, 228), size=17, bold=False)
    label(ctx, "Sazlık", *P(192, 196), size=17, bold=False)

    # ilgi noktaları
    label_off = {"kapi_avlusu": (0, -50), "sazlik_koyu": (-10, -46), "kanallar": (0, 60),
                 "lamassu_tepesi": (30, 56), "zigurat_etegi": (40, 58), "nehir_magarasi": (0, 62),
                 "kamp": (0, 56), "lahmu_alani": (-40, 66)}
    for p in L["pois"]:
        x, y = P(*p["pos"]); col = KIND[p["kind"]][0]
        medallion(ctx, x, y, p["n"], col)
        if p["id"] in L["tablets"]:
            tablet_icon(ctx, x + 32, y - 22)
        ox, oy = label_off[p["id"]]
        label(ctx, p["name"], x + ox, y + oy, size=23)

    # pusula ve ölçek
    cx, cy = MAP_X + MAP_W - 70, MAP_Y + MAP_H - 230
    ctx.set_source_rgba(*hexc("#1c140e", 0.8)); ctx.arc(cx, cy, 46, 0, 2 * math.pi); ctx.fill()
    ctx.set_source_rgba(*hexc("#f7ecd4")); ctx.move_to(cx, cy - 36); ctx.line_to(cx + 11, cy); ctx.line_to(cx - 11, cy)
    ctx.close_path(); ctx.fill()
    ctx.set_source_rgba(*hexc("#b8262b")); ctx.move_to(cx, cy + 36); ctx.line_to(cx + 11, cy); ctx.line_to(cx - 11, cy)
    ctx.close_path(); ctx.fill()
    label(ctx, "K", cx, cy - 52, size=20)
    bx, by = MAP_X + 40, MAP_Y + MAP_H - 40
    ctx.set_source_rgba(*hexc("#1c140e", 0.82)); rrect(ctx, bx - 14, by - 46, 50 * S + 28, 62, 8); ctx.fill()
    for i in range(5):
        ctx.set_source_rgba(*hexc("#f7ecd4" if i % 2 == 0 else "#8a6a44"))
        ctx.rectangle(bx + i * 10 * S, by - 8, 10 * S, 10); ctx.fill()
    label(ctx, "50 m = %d sn yürüyüş" % round(50 / SPEED), bx, by - 18, size=18, bold=False, anchor="l", plate=False)

    # başlık
    font(ctx, 46, True, serif=True); ctx.set_source_rgba(*hexc("#f2d39a"))
    ctx.move_to(MAP_X, 70); ctx.show_text("Kıyı — kuşbakışı harita taslağı")
    font(ctx, 24); ctx.set_source_rgba(*hexc("#d9c39b"))
    ctx.move_to(MAP_X, 112)
    ctx.show_text("Fırat Kıyısı ve Unutulmuş Ova · Seviye 1–4 · 240 × 240 m · Bekçi: Laḫmu")

    # açıklama paneli
    y0 = MAP_Y + MAP_H + 34
    font(ctx, 26, True); ctx.set_source_rgba(*hexc("#f2d39a")); ctx.move_to(MAP_X, y0 + 6); ctx.show_text("İlgi noktaları")
    col_x = [MAP_X, MAP_X + 520, MAP_X + 1040]
    for i, p in enumerate(L["pois"]):
        cxp = col_x[i % 3]; cyp = y0 + 52 + (i // 3) * 52
        medallion(ctx, cxp + 18, cyp - 8, p["n"], KIND[p["kind"]][0], r=16)
        font(ctx, 20, True); ctx.set_source_rgba(*hexc("#f7ecd4")); ctx.move_to(cxp + 46, cyp); ctx.show_text(p["name"])
    y1 = y0 + 52 + 3 * 52 + 10
    font(ctx, 26, True); ctx.set_source_rgba(*hexc("#f2d39a")); ctx.move_to(MAP_X, y1); ctx.show_text("İşaretler")
    items = [("tablet", "Çivi yazısı tableti (5 adet)"), ("main", "Ana patika"), ("side", "Yan patika"),
             ("hidden", "Gizli patika"), ("mon", "Canavar sürüsü"), ("res", "Kaynak (ot, meyve, ruh mantarı)"),
             ("chest", "Sandık"), ("danger", "Tehlike alanı (mini-boss, bekçi)")]
    for i, (k, t) in enumerate(items):
        ix = col_x[i % 3] if i < 6 else col_x[i - 6]
        iy = y1 + 46 + (i // 3) * 46 if i < 6 else y1 + 46 + 2 * 46
        if k == "tablet":
            tablet_icon(ctx, ix + 18, iy - 8)
        elif k in ("main", "side", "hidden"):
            ctx.set_dash({"main": [], "side": [14, 9], "hidden": [3, 9]}[k])
            ctx.set_source_rgba(*hexc("#f4e3bc")); ctx.set_line_width({"main": 12, "side": 7, "hidden": 4}[k])
            ctx.set_line_cap(cairo.LINE_CAP_ROUND); ctx.move_to(ix, iy - 8); ctx.line_to(ix + 36, iy - 8); ctx.stroke()
            ctx.set_dash([])
        elif k == "mon":
            ctx.set_source_rgba(*hexc("#e0412f")); ctx.arc(ix + 18, iy - 8, 8, 0, 2 * math.pi); ctx.fill()
        elif k == "res":
            ctx.set_source_rgba(*hexc("#4f9a36")); ctx.arc(ix + 18, iy - 8, 8, 0, 2 * math.pi); ctx.fill()
        elif k == "chest":
            ctx.set_source_rgba(*hexc("#8a5a2b")); ctx.rectangle(ix + 8, iy - 16, 22, 16); ctx.fill()
            ctx.set_source_rgba(*hexc("#f0c040")); ctx.set_line_width(2.5); ctx.rectangle(ix + 8, iy - 16, 22, 16)
            ctx.stroke()
        elif k == "danger":
            ctx.set_source_rgba(*hexc("#b8262b", 0.5)); ctx.arc(ix + 18, iy - 8, 11, 0, 2 * math.pi); ctx.fill()
        font(ctx, 19); ctx.set_source_rgba(*hexc("#e8dcc2")); ctx.move_to(ix + 46, iy); ctx.show_text(t)

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    surf.write_to_png(OUT)
    print("yazıldı:", os.path.relpath(OUT, ROOT), W, "x", H)
    print("\nYürüme süreleri (patika ağı, %.0f m/sn):" % SPEED)
    for a, b, d, t in travel_table():
        print("  %-28s → %-30s %5.0f m  %4.0f sn" % (a, b, d or -1, t or -1))


if __name__ == "__main__":
    sys.exit(main())
