#!/usr/bin/env bash
# Kan Kardeşi uçtan uca: her sınamada iki ayrı oyun süreci bağlanır, birlikte iner, sonuçları karşılaştırılır (tests/birlik_ikili.gd).
# sunucu/ bağımlılıkları kuruluysa aynı iniş internet sunucusu (yerelde) üzerinden de oynanır.
set -u; cd "$(dirname "$0")/.."; tmp=$(mktemp -d); sv=""; trap '[ -n "$sv" ] && kill "$sv" 2>/dev/null; rm -rf "$tmp"' EXIT
iki() { # <ad> <ayarlar…>
  local d="$tmp/$1"; shift; mkdir -p "$d"
  timeout 110 godot --headless -s res://tests/birlik_ikili.gd -- kur "$d/kur.json" sure=80 "$@" > "$d/kur.log" 2>&1 &
  local a=$!; timeout 110 godot --headless -s res://tests/birlik_ikili.gd -- katil "$d/katil.json" sure=80 "$@" > "$d/katil.log" 2>&1 & wait $a $!; }
iki wifi kat=1 gecikme=0.1 port=47201 & p1=$!
iki kopma kat=3 oldur=kur port=47202 & p2=$!; wait $p1 $p2
iki yenilgi bas=15 kat=20 sv=3 esya=gri port=47203 & p1=$!
if [ -d ../sunucu/node_modules/wrangler ]; then
  node ../sunucu/test/yerel.mjs 47299 > "$tmp/sunucu.log" 2>&1 & sv=$!
  for _ in $(seq 60); do grep -q hazır "$tmp/sunucu.log" && break; sleep 0.5; done
  iki internet kat=1 sunucu=ws://127.0.0.1:47299 & p2=$!; iki hafta kat=1 hafta=1 sunucu=ws://127.0.0.1:47299; wait $p2
fi; wait $p1
python3 - "$tmp" <<'P'
import json,os,sys
t=sys.argv[1]; bad=0
def al(a,r):
    try: return json.load(open(f"{t}/{a}/{r}.json"))
    except Exception: return None
for a in ("wifi","kopma","yenilgi","internet","hafta"):
    if not os.path.isdir(f"{t}/{a}"): print(f"  – {a}: atlandı (sunucu bağımlılıkları kurulu değil)"); continue
    k,g=al(a,"kur"),al(a,"katil"); h=[]
    for r,x in (("kur",k),("katil",g)):
        log=open(f"{t}/{a}/{r}.log",errors="replace").read()
        if "SCRIPT ERROR" in log: h.append(f"{r}: betik hatası\n"+log[log.index("SCRIPT ERROR"):][:400])
        if x is None:
            if not (a=="kopma" and r=="kur"): h.append(f"{r}: sonuç yok\n"+log[-600:])
        else: h+= [f"{r}: {y}" for y in x["hata"]]
    def es(c,m):
        if not c: h.append(m)
    if k and g:
        es(k["tohum"]==g["tohum"],"tohum farklı")
        if a in("wifi","internet","hafta"):
            es(k.get("bitti")==g.get("bitti")=="tamam","kat bitmedi"); K,G=k["katlar"],g["katlar"]
            es([x["kat"] for x in K]==[x["kat"] for x in G],"katlar farklı"); es(all(x["skor"]==y["skor"][::-1] for x,y in zip(K,G)),"taçlar farklı")
            es(k["kazanilan"]==g["kazanilan"],f"yenilen canavar farklı {k['kazanilan']} {g['kazanilan']}"); es(k["ag"][1]/k["gercek_sn"]<12000,"çok veri")
        if a=="hafta":
            for r in(k,g): x=r.get("sira",{}); es((x.get("ben") or {}).get("kat")==1 and x["ben"]["sira"]==1 and len(x["ilk"])==1 and sorted(x["ilk"][0]["ad"])==["Ateş","Su"],f"sıralamada yok {x}")
        if a=="yenilgi": es(k.get("bitti")==g.get("bitti")=="yenildi","ikisi birden yenilmeli"); es(k.get("hala_bagli") and g.get("hala_bagli"),"yenilince bağlantı kalmalı")
    if a=="kopma" and g: es(k is None,"kurucu ölmedi"); es(g.get("bitti")=="tek_surdu" and g.get("kalan")==0,"iniş tek başına sürmedi")
    print(("  ✗ " if h else "  ✓ ")+a+(": "+"; ".join(h) if h else "")); bad|=bool(h)
    if os.environ.get("AYRINTI"): print("    ",k,"\n    ",g)
sys.exit(bad)
P
